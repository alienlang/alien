# [Alien pure view (python) | 27 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Tail-recursively reverse-prepend elements of rxs onto acc.
# local
def xa_acr_rt_rev_prepend(rxs, acc):
    if (rxs is None):
        return acc
    else:
        return xa_acr_rt_rev_prepend(tail(rxs), cons(head(rxs), acc))

# Tail-recursively fold a list of form groups into a single reversed accumulator.
# local
def xa_acr_rt_concat_rev(groups, acc):
    if (groups is None):
        return acc
    else:
        return xa_acr_rt_concat_rev(tail(groups), xa_acr_rt_rev_prepend(head(groups), acc))

# Flatten a list of Alien-S v2 form groups preserving declaration order.
# local
def xa_acr_rt_concat(groups):
    return reverse(xa_acr_rt_concat_rev(groups, None))

# Emit forward normalized x86-64 .data IR for ACR scheduler globals, spinlocks,
# configuration variables, and the 7 first-class ACR actor builtin closures.
def xa_acr_rt_data_ir():
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        xa_rt_data_bclo("rt_acr_clo_monitor", "rt_acr_monitor", 1, __th_8)
                                                                )(xa_rt_data_bclo("rt_acr_clo_recv_mbox_raw", "rt_acr_recv_mbox_raw", 1, __th_7))
                                                        )(xa_rt_data_bclo("rt_acr_clo_recv_timeout", "rt_acr_recv_timeout", 1, __th_6))
                                                )(xa_rt_data_bclo("rt_acr_clo_recv", "rt_acr_recv", 0, __th_5))
                                        )(xa_rt_data_bclo("rt_acr_clo_send", "rt_acr_send", 2, __th_4))
                                )(xa_rt_data_bclo("rt_acr_clo_spawn", "rt_acr_spawn", 2, __th_3))
                        )(xa_rt_data_bclo("rt_acr_clo_self", "rt_acr_self", 0, __th_2))
                )(xa_rt_data_bclo("acr_apply_list_clo", "rt_acr_apply_list_entry", 0, __th_1))
        )(xa_asm(
                None,
                align8(),
                label("acr_inited"),
                quad_data(0),
                label("acr_sched_lock"),
                quad_data(0),
                label("acr_nworkers"),
                quad_data(0),
                label("acr_slice_budget"),
                quad_data(2000),
                label("acr_stack_bytes"),
                quad_data(262144),
                label("acr_max_frame"),
                quad_data(0),
                label("acr_guard_bytes"),
                quad_data(36864),
                label("acr_max_live"),
                quad_data(100000),
                label("acr_max_mbox"),
                quad_data(1000000),
                label("acr_workers_ptr"),
                quad_data(0),
                label("acr_tbl_lock"),
                quad_data(0),
                label("acr_tbl_ptr"),
                quad_data(0),
                label("acr_desc_lock"),
                quad_data(0),
                label("acr_desc_ptr"),
                quad_data(0),
                label("acr_desc_end"),
                quad_data(0),
                label("acr_desc_free"),
                quad_data(0),
                label("acr_rr_seed"),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                label("acr_main_lock"),
                quad_data(0),
                label("acr_main_act"),
                quad_data(0),
                label("acr_use_fsgsbase"),
                quad_data(0),
                label("acr_tc_pgsz"),
                quad_data(0),
                label("acr_pool_cap"),
                quad_data(64),
                label("acr_steal_enabled"),
                quad_data(1),
                label("acr_slab_enabled"),
                quad_data(1),
                label("acr_nursery_bytes"),
                quad_data(16384),
                label("acr_slab_free"),
                quad_data(0),
                label("acr_slab_lock"),
                quad_data(0),
                label("acr_slab_cur"),
                quad_data(0),
                label("acr_slab_end"),
                quad_data(0),
                label("acr_sarg_lock"),
                quad_data(0),
                label("acr_sarg_free"),
                quad_data(0),
                label("acr_sarg_ptr"),
                quad_data(0),
                label("acr_sarg_end"),
                quad_data(0),
                label("acr_desc_batches"),
                quad_data(0),
                label("acr_sarg_batches"),
                quad_data(0),
                label("acr_slab_batches"),
                quad_data(0),
                label("acr_tcp_lock"),
                quad_data(0),
                label("acr_tcp_free"),
                quad_data(0),
                label("acr_tcp_cur"),
                quad_data(0),
                label("acr_tcp_end"),
                quad_data(0),
                label("acr_tcp_batches"),
                quad_data(0),
                label("acr_tc_cache"),
                quad_data(1024),
                label("acr_cblk_lock"),
                quad_data(0),
                label("acr_cblk_ptr"),
                quad_data(0),
                label("acr_cblk_end"),
                quad_data(0),
                label("acr_cblk_free"),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                label("acr_cblk_batches"),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                label("acr_sim_seed"),
                quad_data(0),
                label("acr_sim_rng"),
                quad_data(0),
                label("acr_sim_started"),
                quad_data(0),
                label("acr_sim_tc_oom"),
                quad_data(0),
                label("acr_rmon_lock"),
                quad_data(0),
                label("acr_rmon_head"),
                quad_data(0),
                label("acr_rmon_next_ref"),
                quad_data(1),
                label("acr_rmon_fl_lock"),
                quad_data(0),
                label("acr_rmon_fl_head"),
                quad_data(0),
                label("acr_rwatch_lock"),
                quad_data(0),
                label("acr_rwatch_head"),
                quad_data(0),
                label("acr_rwatch_cnt"),
                quad_data(0),
                label("acr_rwatch_fl_lock"),
                quad_data(0),
                label("acr_rwatch_fl_head"),
                quad_data(0),
                label("acr_conn_fl_lock"),
                quad_data(0),
                label("acr_conn_fl_head"),
                quad_data(0),
                label("acr_sym_ok"),
                quad_data(0),
                label("acr_sym_down"),
                quad_data(0),
                label("acr_sym_normal"),
                quad_data(0),
                label("acr_sym_error"),
                quad_data(0),
                label("acr_mv_pin_budget"),
                quad_data(4096),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                label("acr_tc_attached"),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                label("acr_live_actors"),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                label("acr_slab_cold_pages"),
                quad_data(0),
                label("acr_slab_warm_count"),
                quad_data(0),
                label("acr_reactor_wshards"),
                quad_data(0),
                label("acr_reactor_nwshards"),
                quad_data(0),
                label("acr_idle_sleepers"),
                quad_data(0),
                label("acr_idle_nappers"),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0)
            ))
    )

# Return the exact list of static .data labels defined by xa-acr-rt-data-ir.
def xa_acr_rt_data_labels():
    return [
        "acr_inited",
        "acr_sched_lock",
        "acr_nworkers",
        "acr_slice_budget",
        "acr_stack_bytes",
        "acr_max_frame",
        "acr_guard_bytes",
        "acr_max_live",
        "acr_max_mbox",
        "acr_workers_ptr",
        "acr_tbl_lock",
        "acr_tbl_ptr",
        "acr_desc_lock",
        "acr_desc_ptr",
        "acr_desc_end",
        "acr_desc_free",
        "acr_live_actors",
        "acr_rr_seed",
        "acr_main_lock",
        "acr_main_act",
        "acr_use_fsgsbase",
        "acr_tc_pgsz",
        "acr_pool_cap",
        "acr_steal_enabled",
        "acr_slab_enabled",
        "acr_nursery_bytes",
        "acr_slab_free",
        "acr_slab_lock",
        "acr_slab_cur",
        "acr_slab_end",
        "acr_slab_cold_pages",
        "acr_slab_warm_count",
        "acr_reactor_wshards",
        "acr_reactor_nwshards",
        "acr_sarg_lock",
        "acr_sarg_free",
        "acr_sarg_ptr",
        "acr_sarg_end",
        "acr_desc_batches",
        "acr_sarg_batches",
        "acr_slab_batches",
        "acr_tcp_lock",
        "acr_tcp_free",
        "acr_tcp_cur",
        "acr_tcp_end",
        "acr_tcp_batches",
        "acr_tc_attached",
        "acr_tc_cache",
        "acr_cblk_lock",
        "acr_cblk_ptr",
        "acr_cblk_end",
        "acr_cblk_free",
        "acr_cblk_batches",
        "acr_sim_seed",
        "acr_sim_rng",
        "acr_sim_started",
        "acr_sim_tc_oom",
        "acr_idle_sleepers",
        "acr_idle_nappers",
        "acr_rmon_lock",
        "acr_rmon_head",
        "acr_rmon_next_ref",
        "acr_rmon_fl_lock",
        "acr_rmon_fl_head",
        "acr_rwatch_lock",
        "acr_rwatch_head",
        "acr_rwatch_cnt",
        "acr_rwatch_fl_lock",
        "acr_rwatch_fl_head",
        "acr_conn_fl_lock",
        "acr_conn_fl_head",
        "acr_sym_ok",
        "acr_sym_down",
        "acr_sym_normal",
        "acr_sym_error",
        "acr_mv_pin_budget",
        "acr_apply_list_clo",
        "rt_acr_clo_self",
        "rt_acr_clo_spawn",
        "rt_acr_clo_send",
        "rt_acr_clo_recv",
        "rt_acr_clo_recv_timeout",
        "rt_acr_clo_recv_mbox_raw",
        "rt_acr_clo_monitor"
    ]

# Return the exact quad-label relocation targets referenced by xa-acr-rt-data-ir.
def xa_acr_rt_reloc_targets():
    return [
        "rt_acr_self",
        "rt_acr_spawn",
        "rt_acr_send",
        "rt_acr_recv",
        "rt_acr_recv_timeout",
        "rt_acr_recv_mbox_raw",
        "rt_acr_monitor",
        "rt_acr_apply_list_entry"
    ]

# Subtract one reduction directly in GS-relative memory without clobbering a register.
# local
def xa_acr_x64_decrement_reds(acc):
    return xa_op1(
        "ascii",
        bytes_concat([bytes_u32(746801253), bytes_byte(37), bytes_u32(122880), bytes_byte(1)]),
        acc
    )

# Emit the three-instruction poll, preserving the signed <= 0 slow-path check.
def xa_acr_x64_poll_ir():
    return reverse(xa_asm(None, label("rt_acr_poll"), xa_acr_x64_decrement_reds, jcc("le", "rt_acr_poll_slow"), ret()))

# Subtract one reduction from the r15-pinned TC (tc-r15 x86-64 Android) without touching %gs or a register.
# local
def xa_acr_x64_decrement_reds_r15(acc):
    return xa_op1(
        "ascii",
        bytes_concat([bytes_byte(73), bytes_byte(131), bytes_byte(175), bytes_u32(122880), bytes_byte(1)]),
        acc
    )

# Emit the tc-r15 poll fast path (x86-64 Android), with the same signed <= 0 slow-path check.
# local
def xa_acr_x64_poll_ir_r15():
    return reverse(
        xa_asm(
            None,
            label("rt_acr_poll"),
            xa_acr_x64_decrement_reds_r15,
            jcc("le", "rt_acr_poll_slow"),
            ret()
        )
    )

# Drop a lookup/owner reference; only the last reference takes the freelist lock.
# local
def xa_acr_x64_desc_release_ir():
    return reverse(
        xa_asm(
            None,
            label("rt_acr_desc_release"),
            mov_ri(0, -1),
            lock_xadd_mr(7, 208, 0),
            cmp_ri(0, 1),
            jcc("e", "rt_acr_desc_recycle"),
            ret()
        )
    )

# Raw Linux mremap (x86-64 syscall 25; the SysV 4th argument moves from rcx to r10) for the page-table moves of
# linear packed-vector sends (rt_acr_mv_detach / rt_acr_mv_adopt), and madvise (28) for their copy fallback.
# local
def xa_acr_x64_mremap_ir():
    return reverse(
        xa_asm(
            None,
            label("rt_acr_sys_mremap"),
            mov_rr(10, 1),
            mov_ri(0, 25),
            syscall(),
            ret(),
            label("rt_acr_madvise"),
            mov_ri(0, 28),
            syscall(),
            ret()
        )
    )

# Prepend n qword stores of rax ([rdi+off], [rdi+off+8], ...) onto the reverse x86-64 IR accumulator acc.
# local
def xa_acr_x64_zero_qwords(off, n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_acr_x64_zero_qwords(al_wrap((off + 8)), al_wrap((n - 1)), xa_op3("mov-mr", 7, off, 0, acc))

# Clear a retired descriptor (32 qwords) or the five control/root regions of an off-stack TC (as xa-acr-a64-clear-ir
# does) with straight-line stores of a zeroed rax, clobbering only rax: short rep stosq runs pay microcode startup.
# local
def xa_acr_x64_clear_ir():
    return reverse(
        xa_asm(
            None,
            label("rt_acr_clear_desc"),
            xor_rr(0, 0),
            xa_acr_x64_zero_qwords(0, 32),
            ret(),
            label("rt_acr_clear_tc"),
            xor_rr(0, 0),
            xa_acr_x64_zero_qwords(0, 64),
            xa_acr_x64_zero_qwords(63392, 4),
            xa_acr_x64_zero_qwords(65472, 8),
            xa_acr_x64_zero_qwords(69632, 21),
            xa_acr_x64_zero_qwords(122880, 16),
            ret()
        )
    )

# Combine the context switch, scheduler fast paths, and the off-stack reset helper.
def xa_acr_rt_asm_ir():
    return xa_acr_rt_concat([
        xa_acr_x64_switch_ir(),
        xa_acr_x64_trampoline_ir(),
        xa_acr_x64_init_frame_ir(),
        xa_acr_x64_poll_ir(),
        xa_acr_x64_desc_release_ir(),
        xa_acr_x64_clear_ir(),
        xa_acr_x64_mremap_ir()
    ])

# Combine the tc-r15 (x86-64 Android) context switch and poll with the shared x86-64 ACR stubs: zero %gs access,
# FSGSBASE or arch_prctl.
def xa_acr_rt_asm_ir_r15():
    return xa_acr_rt_concat([
        xa_acr_x64_switch_ir_r15(),
        xa_acr_x64_trampoline_ir(),
        xa_acr_x64_init_frame_ir(),
        xa_acr_x64_poll_ir_r15(),
        xa_acr_x64_desc_release_ir(),
        xa_acr_x64_clear_ir(),
        xa_acr_x64_mremap_ir()
    ])

# Declare handwritten ASM root signatures checked by xa-acr-check-asm-calls.
def xa_acr_rt_asm_roots():
    return [
        ["rt_acr_ctx_switch", ["i64", "i64", "i64"], None],
        ["rt_acr_ctx_init_frame", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_poll", None, None],
        ["rt_acr_desc_release", ["i64"], None],
        ["rt_acr_clear_tc", ["i64"], None],
        ["rt_acr_clear_desc", ["i64"], None],
        ["rt_acr_sys_mremap", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_madvise", ["i64", "i64", "i64"], ["i64"]]
    ]

# Return any stock runtime routines referenced directly from handwritten ASM IR.
def xa_acr_rt_stock_asm_refs():
    return None

# Return static AIR (data ...) forms for ACR env keys, symbols, and diagnostics.
# local
def xa_acr_rt_data_forms():
    return [
        [sym("data"), "acr_d_env_workers", "raw", "ALIEN_ACR_WORKERS="],
        [sym("data"), "acr_d_env_budget", "raw", "ALIEN_ACR_BUDGET="],
        [sym("data"), "acr_d_env_stack_kb", "raw", "ALIEN_ACR_STACK_KB="],
        [sym("data"), "acr_d_env_max_live", "raw", "ALIEN_ACR_MAX_LIVE="],
        [sym("data"), "acr_d_env_max_mbox", "raw", "ALIEN_ACR_MAX_MBOX="],
        [sym("data"), "acr_d_env_fsgsbase", "raw", "ALIEN_ACR_FSGSBASE="],
        [sym("data"), "acr_d_env_pool_cap", "raw", "ALIEN_ACR_POOL_CAP="],
        [sym("data"), "acr_d_env_work_steal", "raw", "ALIEN_ACR_WORK_STEAL="],
        [sym("data"), "acr_d_env_slab", "raw", "ALIEN_ACR_SLAB="],
        [sym("data"), "acr_d_env_guard_pages", "raw", "ALIEN_ACR_GUARD_PAGES="],
        [sym("data"), "acr_d_env_nursery_kb", "raw", "ALIEN_ACR_NURSERY_KB="],
        [sym("data"), "acr_d_env_sim_seed", "raw", "ALIEN_ACR_SIM_SEED="],
        [sym("data"), "acr_d_env_sim_tc_oom", "raw", "ALIEN_ACR_SIM_TC_OOM="],
        [sym("data"), "acr_d_env_tc_cache", "raw", "ALIEN_ACR_TC_CACHE="],
        [sym("data"), "acr_d_auxv_path", "raw", "/proc/self/auxv"],
        [
            sym("data"),
            "acr_d_down_normal",
            "raw",
            [
                5,
                4,
                4,
                0,
                0,
                0,
                100,
                111,
                119,
                110,
                5,
                8,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                5,
                4,
                6,
                0,
                0,
                0,
                110,
                111,
                114,
                109,
                97,
                108
            ]
        ],
        [
            sym("data"),
            "acr_d_down_error",
            "raw",
            [
                5,
                4,
                4,
                0,
                0,
                0,
                100,
                111,
                119,
                110,
                5,
                8,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                5,
                4,
                5,
                0,
                0,
                0,
                101,
                114,
                114,
                111,
                114,
                0
            ]
        ],
        [sym("data"), "acr_d_sym_ok", "string", "ok"],
        [sym("data"), "acr_d_sym_err", "string", "err"],
        [sym("data"), "acr_d_sym_down", "string", "down"],
        [sym("data"), "acr_d_sym_normal", "string", "normal"],
        [sym("data"), "acr_d_sym_error", "string", "error"],
        [sym("data"), "acr_d_sym_noproc", "string", "noproc"],
        [sym("data"), "acr_d_msg_not_pid", "string", "Expected pid\n"],
        [sym("data"), "acr_d_msg_sched_err", "string", "ACR scheduler initialization error\n"],
        [sym("data"), "acr_d_msg_spawn_err", "string", "ACR actor spawn error\n"],
        [sym("data"), "acr_d_msg_max_live", "string", "ACR max live actors limit exceeded\n"],
        [sym("data"), "acr_d_msg_cap_err", "string", "ACR actor capture copy error\n"],
        [sym("data"), "acr_d_msg_net_err", "string", "Remote actor send is not supported in ACR mode\n"],
        [
            sym("data"),
            "acr_d_msg_not_actor",
            "string",
            "Actor operation called from non-actor native thread\n"
        ],
        [sym("data"), "acr_d_msg_id_ovf", "string", "ACR local actor ID space exhausted\n"],
        [sym("data"), "acr_d_msg_mbox_full", "string", "ACR actor mailbox capacity exceeded\n"],
        [
            sym("data"),
            "acr_d_msg_mv_timeout",
            "string",
            "recv-i64-vec/recv-f64-vec: timed out waiting for a packed vector\n"
        ],
        [
            sym("data"),
            "acr_d_msg_mv_kind",
            "string",
            "recv-i64-vec/recv-f64-vec: message is not the expected packed vector\n"
        ],
        [
            sym("data"),
            "acr_d_msg_mv_remap",
            "string",
            "ACR linear send: heap pages could not be restored after a failed remap"
        ],
        [sym("data"), "acr_d_err_pfx", "string", "Error: "],
        [sym("data"), "acr_d_nl", "string", "\n"]
    ]

# Return Alien-S v2 routines for env config parsing, the refcounted descriptor pool,
# 65536-bucket actor hash table, runqueue helpers, and lazy main actor setup.
# local
def xa_acr_rt_core_routines():
    return [
        [
            sym("routine"),
            "rt_acr_parse_env_u64",
            [
                [sym("key_ptr"), sym("i64")],
                [sym("key_len"), sym("i64")],
                [sym("def_val"), sym("i64")],
                [sym("min_val"), sym("i64")],
                [sym("max_val"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let-mv"),
                [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
                [sym("call"), "rt_w2p_env_get", sym("key_ptr"), sym("key_len")],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("vp"), 0], [sym("<="), sym("vl"), 0]],
                    [sym("ret"), sym("def_val")]
                ],
                [
                    sym("let"),
                    [[sym("acc"), sym("i64"), 0], [sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("vl")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("c"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("vp")], sym("i")]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("<"), sym("c"), 48], [sym(">"), sym("c"), 57]],
                                [sym("ret"), sym("def_val")]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("acc"), 900000000000000000],
                                [sym("set!"), sym("acc"), sym("max_val")],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10], [sym("-"), sym("c"), 48]]],
                                    [sym("if"), [sym(">"), sym("acc"), sym("max_val")], [sym("set!"), sym("acc"), sym("max_val")]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("if"), [sym("<"), sym("acc"), sym("min_val")], [sym("ret"), sym("min_val")]],
                    [sym("if"), [sym(">"), sym("acc"), sym("max_val")], [sym("ret"), sym("max_val")]],
                    [sym("ret"), sym("acc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_parse_sim_seed",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let-mv"),
                [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
                [sym("call"), "rt_w2p_env_get", [sym("val->i64"), [sym("data"), "acr_d_env_sim_seed"]], 19],
                [sym("if"), [sym("or"), [sym("=="), sym("vp"), 0], [sym("<="), sym("vl"), 0]], [sym("ret"), 0]],
                [
                    sym("let"),
                    [[sym("acc"), sym("i64"), 0], [sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("vl")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("c"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("vp")], sym("i")]]
                                ],
                                [sym("digit"), sym("i64"), [sym("-"), sym("c"), 48]]
                            ],
                            [sym("if"), [sym("or"), [sym("<"), sym("c"), 48], [sym(">"), sym("c"), 57]], [sym("ret"), 0]],
                            [
                                sym("if"),
                                [sym("u>"), sym("acc"), [sym("udiv"), [sym("-"), -1, sym("digit")], 10]],
                                [sym("ret"), 0]
                            ],
                            [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10], sym("digit")]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("ret"), sym("acc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_sim_rand",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("rp"), sym("i64"), [sym("sym-addr"), "acr_sim_rng"]],
                    [sym("x0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], 0]],
                    [sym("x1"), sym("i64"), [sym("xor"), sym("x0"), [sym("shr"), sym("x0"), 12]]],
                    [sym("x2"), sym("i64"), [sym("xor"), sym("x1"), [sym("shl"), sym("x1"), 25]]],
                    [sym("x3"), sym("i64"), [sym("xor"), sym("x2"), [sym("shr"), sym("x2"), 27]]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rp")], 0, sym("x3")],
                [sym("ret"), [sym("*"), sym("x3"), 2685821657736338717]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_scrub_qwords",
            [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("if"),
                        [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8, 0], 0],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8, 0, 0]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_scrub_tc",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_acr_scrub_qwords", sym("tc"), 64],
            [sym("call-void"), "rt_acr_scrub_qwords", [sym("+"), sym("tc"), 63392], 4],
            [sym("call-void"), "rt_acr_scrub_qwords", [sym("+"), sym("tc"), 65472], 8],
            [sym("call-void"), "rt_acr_scrub_qwords", [sym("+"), sym("tc"), 69632], 21],
            [sym("call-void"), "rt_acr_scrub_qwords", [sym("+"), sym("tc"), 122880], 16]
        ],
        [
            sym("routine"),
            "rt_acr_tc_ffi_release",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("cur"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064]], 0, 0],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                    [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                [sym("if"), [sym("!="), sym("sz"), 0], [sym("sys-void"), sym("munmap"), sym("cur"), sym("sz")]],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70080]], 0], 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70080]], 0, 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_slab_cold_push_locked",
            [[sym("stk"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("i64"), [sym("sym-addr"), "acr_slab_cold_pages"]],
                    [sym("pg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp")], 0]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("pg"), 0],
                        [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pg")], 8], 510]
                    ],
                    [
                        sym("let"),
                        [[sym("np"), sym("i64"), [sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]]],
                        [sym("if"), [sym("or"), [sym("<="), sym("np"), 0], [sym("u>"), sym("np"), -4096]], [sym("ret")]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 0, sym("pg")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 8, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cp")], 0, sym("np")],
                        [sym("set!"), sym("pg"), sym("np")]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pg")], 8]]],
                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("pg")], sym("cnt"), 8, 16, sym("stk")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pg")], 8, [sym("+"), sym("cnt"), 1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_slab_cold_pop_locked",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("i64"), [sym("sym-addr"), "acr_slab_cold_pages"]],
                    [sym("pg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp")], 0]]
                ],
                [sym("if"), [sym("=="), sym("pg"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pg")], 8]]],
                    [
                        sym("if"),
                        [sym("<="), sym("cnt"), 0],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("cp")],
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pg")], 0]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("pg"), 4096],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("ni"), sym("i64"), [sym("-"), sym("cnt"), 1]],
                            [sym("stk"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("pg")], sym("ni"), 8, 16]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("ni"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("cp")],
                                    0,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pg")], 0]
                                ],
                                [sym("sys-void"), sym("munmap"), sym("pg"), 4096]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pg")], 8, sym("ni")]
                        ],
                        [sym("ret"), sym("stk")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_alloc_actor_region",
            None,
            sym("->"),
            [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("ssz"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]], 0]
                    ],
                    [
                        sym("nsz"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                    ],
                    [
                        sym("slab"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("slab"), 0],
                    [
                        sym("let*"),
                        [
                            [
                                sym("slot_sz"),
                                sym("i64"),
                                [
                                    sym("+"),
                                    [sym("+"), sym("ssz"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 147456, 135168]],
                                    sym("nsz")
                                ]
                            ],
                            [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("slot_sz"), 3, 34, -1, 0]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                            [sym("ret"), 0, 0, 0, 0]
                        ],
                        [
                            sym("if"),
                            [
                                sym("<"),
                                [
                                    sym("sys"),
                                    sym("mprotect"),
                                    sym("m"),
                                    [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096],
                                    0
                                ],
                                0
                            ],
                            [sym("progn"), [sym("sys-void"), sym("munmap"), sym("m"), sym("slot_sz")], [sym("ret"), 0, 0, 0, 0]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("tc"), sym("i64"), [sym("+"), sym("m"), sym("ssz")]],
                                [sym("ns"), sym("i64"), [sym("+"), sym("tc"), 123008]]
                            ],
                            [sym("ret"), sym("m"), sym("tc"), sym("ns"), [sym("+"), sym("ns"), sym("nsz")]]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("slot_sz"),
                            sym("i64"),
                            [
                                sym("+"),
                                [sym("+"), sym("ssz"), sym("nsz")],
                                [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 12288]
                            ]
                        ],
                        [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_slab_lock"]],
                        [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_slab_free"]],
                        [sym("stk"), sym("i64"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("mslot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124064]]],
                        [
                            sym("if"),
                            [sym("!="), sym("mslot"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("b"),
                                        sym("i64"),
                                        [
                                            sym("call"),
                                            "rt_acr_mag_pop",
                                            sym("mslot"),
                                            112,
                                            120,
                                            sym("lk"),
                                            [sym("sym-addr"), "acr_slab_batches"]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("b"), 0],
                                    [
                                        sym("let"),
                                        [[sym("ns"), sym("i64"), [sym("+"), sym("b"), 896]]],
                                        [
                                            sym("ret"),
                                            [sym("-"), [sym("-"), sym("b"), sym("ssz")], 2560],
                                            0,
                                            sym("ns"),
                                            [sym("+"), sym("ns"), sym("nsz")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [
                        sym("let"),
                        [
                            [
                                sym("b"),
                                sym("i64"),
                                [sym("call"), "rt_acr_glob_pop", sym("fp"), [sym("sym-addr"), "acr_slab_batches"], 112, 120]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("b"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_slab_warm_add_locked", -1],
                                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                [
                                    sym("let"),
                                    [[sym("ns"), sym("i64"), [sym("+"), sym("b"), 896]]],
                                    [
                                        sym("ret"),
                                        [sym("-"), [sym("-"), sym("b"), sym("ssz")], 2560],
                                        0,
                                        sym("ns"),
                                        [sym("+"), sym("ns"), sym("nsz")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("cstk"), sym("i64"), [sym("call"), "rt_acr_slab_cold_pop_locked"]]],
                        [
                            sym("if"),
                            [sym("!="), sym("cstk"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                [
                                    sym("let"),
                                    [[sym("ns"), sym("i64"), [sym("+"), [sym("+"), sym("cstk"), sym("ssz")], 3456]]],
                                    [sym("ret"), sym("cstk"), 0, sym("ns"), [sym("+"), sym("ns"), sym("nsz")]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("cur"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_cur"]], 0]
                            ],
                            [
                                sym("end"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_end"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("cur"), 0],
                                [sym("u>"), [sym("+"), sym("cur"), sym("slot_sz")], sym("end")]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("chunk_sz"), sym("i64"), [sym("*"), sym("slot_sz"), 256]],
                                    [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("chunk_sz"), 3, 34, -1, 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0, 0, 0, 0]]
                                ],
                                [sym("set!"), sym("cur"), sym("m")],
                                [sym("set!"), sym("end"), [sym("+"), sym("m"), sym("chunk_sz")]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_end"]], 0, sym("end")]
                            ]
                        ],
                        [sym("set!"), sym("stk"), sym("cur")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_cur"]],
                            0,
                            [sym("+"), sym("cur"), sym("slot_sz")]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                    [
                        sym("let"),
                        [[sym("ns"), sym("i64"), [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 3456]]],
                        [sym("ret"), sym("stk"), 0, sym("ns"), [sym("+"), sym("ns"), sym("nsz")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_free_actor_region",
            [
                [sym("stk"), sym("i64")],
                [sym("tc"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("rb"), sym("i64")],
                [sym("ssz"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("or"), [sym("=="), sym("stk"), 0], [sym("<="), sym("ssz"), 0]], [sym("ret")]],
            [
                sym("let*"),
                [
                    [
                        sym("nsz"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                    ],
                    [
                        sym("slab"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0]
                    ],
                    [sym("b"), sym("i64"), [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 2560]],
                    [
                        sym("cns"),
                        sym("i64"),
                        [sym("if"), [sym("=="), sym("slab"), 0], [sym("+"), sym("tc"), 123008], [sym("+"), sym("b"), 896]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("ns"), 0], [sym("!="), sym("ns"), sym("cns")]],
                    [sym("sys-void"), sym("munmap"), sym("ns"), sym("nsz")]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("rb"), 0], [sym("!="), sym("rb"), [sym("+"), sym("cns"), sym("nsz")]]],
                    [sym("sys-void"), sym("munmap"), sym("rb"), 4096]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("slab"), 0],
                    [
                        sym("let"),
                        [
                            [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_slab_lock"]],
                            [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_slab_free"]],
                            [sym("mslot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124064]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("mslot"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("call-void"),
                                    "rt_acr_mag_push",
                                    sym("mslot"),
                                    sym("b"),
                                    112,
                                    120,
                                    sym("lk"),
                                    [sym("sym-addr"), "acr_slab_batches"]
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("lk")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("b")],
                            112,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0, sym("b")],
                        [sym("call-void"), "rt_acr_slab_warm_add_locked", 1],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tc"), [sym("+"), sym("stk"), sym("ssz")]],
                    [
                        sym("sys-void"),
                        sym("munmap"),
                        sym("stk"),
                        [
                            sym("+"),
                            [sym("+"), sym("ssz"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 147456, 135168]],
                            sym("nsz")
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                        [sym("sys-void"), sym("munmap"), sym("stk"), sym("ssz")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_slab_warm_add_locked",
            [[sym("delta"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_warm_count"]]]],
                [
                    sym("store-rel"),
                    sym("i64"),
                    sym("p"),
                    0,
                    [sym("+"), [sym("load"), sym("i64"), sym("p"), 0], sym("delta")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_slab_detach_excess",
            [[sym("gb"), sym("i64")], [sym("fp"), sym("i64")], [sym("keep"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("bp"), sym("i64"), sym("gb")],
                    [sym("sp"), sym("i64"), sym("fp")],
                    [sym("room"), sym("i64"), sym("keep")]
                ],
                [
                    sym("while"),
                    [sym(">="), sym("room"), 32],
                    [
                        sym("let"),
                        [[sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0]]],
                        [sym("if"), [sym("=="), sym("b"), 0], [sym("break")]],
                        [sym("set!"), sym("bp"), [sym("+"), sym("b"), 120]],
                        [sym("set!"), sym("room"), [sym("-"), sym("room"), 32]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0]]],
                    [
                        sym("if"),
                        [sym("!="), sym("b"), 0],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("bp")],
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 120]
                            ],
                            [sym("call-void"), "rt_acr_slab_warm_add_locked", -32],
                            [sym("ret"), sym("b")]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("room"), 0],
                    [
                        sym("let"),
                        [[sym("s"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]]],
                        [sym("if"), [sym("=="), sym("s"), 0], [sym("ret"), 0]],
                        [sym("set!"), sym("sp"), [sym("+"), sym("s"), 112]],
                        [sym("set!"), sym("room"), [sym("-"), sym("room"), 1]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("s"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]]],
                    [
                        sym("if"),
                        [sym("!="), sym("s"), 0],
                        [
                            sym("let"),
                            [[sym("last"), sym("i64"), sym("s")], [sym("k"), sym("i64"), 1]],
                            [
                                sym("while"),
                                [
                                    sym("and"),
                                    [sym("<"), sym("k"), 32],
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("last")], 112], 0]
                                ],
                                [sym("set!"), sym("last"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("last")], 112]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("sp")],
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("last")], 112]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("last")], 112, 0],
                            [sym("call-void"), "rt_acr_slab_warm_add_locked", [sym("-"), 0, sym("k")]]
                        ]
                    ],
                    [sym("ret"), sym("s")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_slab_reclaim_yield",
            [
                [sym("w"), sym("i64")],
                [sym("wseq_s"), sym("i64")],
                [sym("dl"), sym("i64")],
                [sym("epfd"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 32], sym("wseq_s")],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym(">"), sym("dl"), 0],
                [
                    sym("let"),
                    [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl")]],
                        [sym("ret"), 1]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym(">="), sym("epfd"), 0],
                [sym("if"), [sym(">"), [sym("call"), "rt_w1s_ppoll_fd", sym("epfd"), 1, 0], 0], [sym("ret"), 1]]
            ],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_acr_slab_reclaim_idle",
            [[sym("w"), sym("i64")], [sym("wseq_s"), sym("i64")], [sym("dl"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("ssz"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]], 0]
                    ],
                    [
                        sym("nsz"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                    ],
                    [
                        sym("slot_sz"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("+"), sym("ssz"), sym("nsz")],
                            [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 12288]
                        ]
                    ],
                    [
                        sym("pcap"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0]
                    ],
                    [sym("keep"), sym("i64"), [sym("if"), [sym("<="), sym("pcap"), 16], 0, 64]],
                    [sym("warm"), sym("i64"), [sym("sym-addr"), "acr_slab_warm_count"]],
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_slab_lock"]],
                    [sym("gb"), sym("i64"), [sym("sym-addr"), "acr_slab_batches"]],
                    [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_slab_free"]],
                    [sym("sp_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 256]]],
                    [
                        sym("shs"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0]
                    ],
                    [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72]],
                    [
                        sym("sh"),
                        sym("i64"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("shs"), 0],
                                [sym(">="), sym("wid"), 0],
                                [
                                    sym("<"),
                                    sym("wid"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0]
                                ]
                            ],
                            [sym("+"), sym("shs"), [sym("shl"), sym("wid"), 7]],
                            0
                        ]
                    ],
                    [
                        sym("epfd"),
                        sym("i64"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("sh"), 0],
                                [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 32], 0]
                            ],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sh")], 8],
                            -1
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<="), sym("pcap"), 16],
                    [
                        sym("let"),
                        [
                            [
                                sym("mslot"),
                                sym("i64"),
                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48], 124064]
                            ]
                        ],
                        [
                            sym("while"),
                            [
                                sym("and"),
                                [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 8], sym("pcap")],
                                [
                                    sym("=="),
                                    [sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
                                    0
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 0]],
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 112]],
                                    [sym("s0"), sym("i64"), [sym("-"), [sym("-"), sym("b"), sym("ssz")], 2560]]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 0, sym("nxt")],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("mslot")],
                                    8,
                                    [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mslot")], 8], 1]
                                ],
                                [sym("call-void"), "rt_acr_madvise_inward", sym("s0"), [sym("+"), sym("s0"), sym("slot_sz")]],
                                [sym("call-void"), "rt_spin_lock", sym("lk")],
                                [sym("call-void"), "rt_acr_slab_cold_push_locked", sym("s0")],
                                [sym("call-void"), "rt_spin_unlock", sym("lk")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [
                        sym("and"),
                        [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("warm")], 0], sym("keep")],
                        [
                            sym("=="),
                            [sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
                            0
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("batch"), sym("i64"), 0], [sym("cnt"), sym("i64"), 0]],
                        [sym("call-void"), "rt_spin_lock", sym("lk")],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 32], sym("wseq_s")],
                                [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("warm")], 0], sym("keep")]
                            ],
                            [
                                sym("set!"),
                                sym("batch"),
                                [sym("call"), "rt_acr_slab_detach_excess", sym("gb"), sym("fp"), sym("keep")]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                        [sym("if"), [sym("=="), sym("batch"), 0], [sym("break")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), sym("batch")]],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 112]],
                                        [sym("s0"), sym("i64"), [sym("-"), [sym("-"), sym("cur"), sym("ssz")], 2560]]
                                    ],
                                    [sym("call-void"), "rt_acr_madvise_inward", sym("s0"), [sym("+"), sym("s0"), sym("slot_sz")]],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("cnt"), 32],
                                        [
                                            sym("progn"),
                                            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("sp_buf")], sym("cnt"), 8, 0, sym("s0")],
                                            [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_spin_lock", sym("lk")],
                                            [sym("call-void"), "rt_acr_slab_cold_push_locked", sym("s0")],
                                            [sym("call-void"), "rt_spin_unlock", sym("lk")]
                                        ]
                                    ],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("cnt"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_lock", sym("lk")],
                                [
                                    sym("let"),
                                    [[sym("j"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("j"), sym("cnt")],
                                        [
                                            sym("call-void"),
                                            "rt_acr_slab_cold_push_locked",
                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("sp_buf")], sym("j"), 8, 0]
                                        ],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                    ]
                                ],
                                [sym("call-void"), "rt_spin_unlock", sym("lk")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("tlk"), sym("i64"), [sym("sym-addr"), "acr_tcp_lock"]],
                        [sym("tgb"), sym("i64"), [sym("sym-addr"), "acr_tcp_batches"]],
                        [sym("keep_b"), sym("i64"), [sym("if"), [sym("<="), sym("pcap"), 16], 0, 2]]
                    ],
                    [
                        sym("while"),
                        [
                            sym("and"),
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tgb")], 0], 0],
                            [
                                sym("=="),
                                [sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
                                0
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("tb"), sym("i64"), 0]],
                            [sym("call-void"), "rt_spin_lock", sym("tlk")],
                            [
                                sym("if"),
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 32], sym("wseq_s")],
                                [
                                    sym("let"),
                                    [
                                        [sym("prev"), sym("i64"), 0],
                                        [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tgb")], 0]],
                                        [sym("seen"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("and"), [sym("!="), sym("cur"), 0], [sym("<"), sym("seen"), sym("keep_b")]],
                                        [sym("set!"), sym("prev"), sym("cur")],
                                        [
                                            sym("set!"),
                                            sym("cur"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 122952]], 0]
                                        ],
                                        [sym("set!"), sym("seen"), [sym("+"), sym("seen"), 1]]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("cur"), 0],
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 122992]], 0], 0]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("nxt"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 122952]], 0]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("prev"), 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tgb")], 0, sym("nxt")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("prev"), 122952]], 0, sym("nxt")]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 122952]], 0, 0],
                                            [sym("set!"), sym("tb"), sym("cur")]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_spin_unlock", sym("tlk")],
                            [sym("if"), [sym("=="), sym("tb"), 0], [sym("break")]],
                            [
                                sym("let"),
                                [[sym("c"), sym("i64"), sym("tb")]],
                                [
                                    sym("while"),
                                    [sym("!="), sym("c"), 0],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("nx"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("c"), 122944]], 0]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_acr_tc_drop_cold_pages", sym("c")],
                                        [sym("set!"), sym("c"), sym("nx")]
                                    ]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tb"), 122992]], 0, 1],
                            [sym("call-void"), "rt_spin_lock", sym("tlk")],
                            [
                                sym("let"),
                                [[sym("tail"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tgb")], 0]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("tail"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tgb")], 0, sym("tb")],
                                    [
                                        sym("progn"),
                                        [
                                            sym("while"),
                                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tail"), 122952]], 0], 0],
                                            [
                                                sym("set!"),
                                                sym("tail"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tail"), 122952]], 0]
                                            ]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tail"), 122952]], 0, sym("tb")]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_spin_unlock", sym("tlk")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_glob_pop",
            [
                [sym("fp"), sym("i64")],
                [sym("gbatch"), sym("i64")],
                [sym("link"), sym("i64")],
                [sym("blink"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0]]],
                [
                    sym("if"),
                    [sym("!="), sym("h"), 0],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("fp")],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("h"), sym("link")]], 0]
                        ],
                        [sym("ret"), sym("h")]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("gbatch")], 0]]],
                [sym("if"), [sym("=="), sym("b"), 0], [sym("ret"), 0]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("gbatch")],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), sym("blink")]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("fp")],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), sym("link")]], 0]
                ],
                [sym("ret"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tc_get",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_tcp_lock"]],
                    [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_tcp_free"]],
                    [sym("batches"), sym("i64"), [sym("sym-addr"), "acr_tcp_batches"]],
                    [sym("mslot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124088]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("mslot"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("tc"),
                                sym("i64"),
                                [sym("call"), "rt_acr_mag_pop", sym("mslot"), 122944, 122952, sym("lk"), sym("batches")]
                            ]
                        ],
                        [sym("if"), [sym("!="), sym("tc"), 0], [sym("ret"), sym("tc")]]
                    ]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("let"),
                    [[sym("tc"), sym("i64"), [sym("call"), "rt_acr_glob_pop", sym("fp"), sym("batches"), 122944, 122952]]],
                    [
                        sym("if"),
                        [sym("!="), sym("tc"), 0],
                        [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("tc")]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("cur"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_cur"]], 0]
                        ],
                        [
                            sym("end"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_end"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("cur"), sym("end")],
                        [
                            sym("let"),
                            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, 4325376, 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0]]
                            ],
                            [sym("set!"), sym("cur"), sym("m")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_end"]],
                                0,
                                [sym("+"), sym("m"), 4325376]
                            ]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_cur"]],
                        0,
                        [sym("+"), sym("cur"), 135168]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                    [sym("ret"), sym("cur")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_madvise_pages",
            [[sym("lo"), sym("i64")], [sym("hi"), sym("i64")], [sym("pg"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("a"),
                        sym("i64"),
                        [sym("and"), [sym("+"), sym("lo"), [sym("-"), sym("pg"), 1]], [sym("-"), 0, sym("pg")]]
                    ],
                    [sym("b"), sym("i64"), [sym("and"), sym("hi"), [sym("-"), 0, sym("pg")]]]
                ],
                [
                    sym("if"),
                    [sym("u<"), sym("a"), sym("b")],
                    [sym("call"), "rt_acr_madvise", sym("a"), [sym("-"), sym("b"), sym("a")], 4]
                ],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_madvise_inward",
            [[sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("pg"), sym("i64"), 0]],
                [
                    sym("impl"),
                    [sym("apple"), [sym("set!"), sym("pg"), 16384]],
                    [
                        sym("portable"),
                        [
                            sym("progn"),
                            [
                                sym("set!"),
                                sym("pg"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_pgsz"]], 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("pg"), 0],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("pg"), [sym("call"), "rt_acr_probe_pagesz"]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("pg"), 0],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_pgsz"]], 0, sym("pg")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_acr_madvise_pages", sym("lo"), sym("hi"), sym("pg")],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tc_drop_cold_pages",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("pg"), sym("i64"), 0],
                    [
                        sym("room"),
                        sym("i64"),
                        [
                            sym("if"),
                            [
                                sym("u<"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69936]], 0],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69944]], 0]
                            ],
                            1,
                            0
                        ]
                    ]
                ],
                [
                    sym("impl"),
                    [sym("apple"), [sym("set!"), sym("pg"), 16384]],
                    [
                        sym("portable"),
                        [
                            sym("set!"),
                            sym("pg"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_pgsz"]], 0]
                        ]
                    ]
                ],
                [sym("if"), [sym("=="), sym("pg"), 0], [sym("ret")]],
                [
                    sym("if"),
                    [sym("!="), sym("room"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_madvise_pages", sym("tc"), [sym("+"), sym("tc"), 69632], sym("pg")],
                        [
                            sym("call-void"),
                            "rt_acr_madvise_pages",
                            [sym("+"), sym("tc"), 73728],
                            [sym("+"), sym("tc"), 122880],
                            sym("pg")
                        ]
                    ],
                    [sym("call-void"), "rt_acr_madvise_pages", sym("tc"), [sym("+"), sym("tc"), 122880], sym("pg")]
                ],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tc_put",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_tcp_lock"]],
                    [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_tcp_free"]],
                    [sym("mslot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124088]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("mslot"), 0],
                        [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0], 64]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("mslot"), 24]]],
                            [sym("d"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("dp"), 0], 1]]
                        ],
                        [
                            sym("if"),
                            [sym("<="), sym("d"), -16],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), sym("dp"), 0, 0],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0, sym("d")]
                            ],
                            [sym("store"), sym("i64"), sym("dp"), 0, sym("d")]
                        ]
                    ],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0, -1]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122992]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 123000]], 0, 0],
                [
                    sym("if"),
                    [
                        sym("<="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0],
                        16
                    ],
                    [sym("call-void"), "rt_acr_tc_drop_cold_pages", sym("tc")]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("mslot"), 0],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_acr_mag_push",
                            sym("mslot"),
                            sym("tc"),
                            122944,
                            122952,
                            sym("lk"),
                            [sym("sym-addr"), "acr_tcp_batches"]
                        ],
                        [sym("ret")]
                    ]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 122944]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0, sym("tc")],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tc_fresh",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("call"), "rt_acr_tc_alloc"]]],
                [sym("if"), [sym("=="), sym("tc"), 0], [sym("ret"), 0]],
                [sym("call-void"), "rt_acr_clear_tc", sym("tc")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0, sym("tc")],
                [sym("store"), sym("val"), [sym("i64->ptr"), sym("tc")], 65480, [None]],
                [sym("ret"), sym("tc")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tc_alloc",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("call"), "rt_acr_tc_get"]]],
                [
                    sym("if"),
                    [sym("!="), sym("tc"), 0],
                    [
                        sym("let"),
                        [[sym("mslot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124088]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("mslot"), 0],
                                [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0], 64]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("mslot"), 24]]],
                                    [sym("d"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), sym("dp"), 0], 1]]
                                ],
                                [
                                    sym("if"),
                                    [sym(">="), sym("d"), 16],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), sym("dp"), 0, 0],
                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0, sym("d")]
                                    ],
                                    [sym("store"), sym("i64"), sym("dp"), 0, sym("d")]
                                ]
                            ],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0, 1]
                        ]
                    ]
                ],
                [sym("ret"), sym("tc")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_fn_needs_tc",
            [[sym("fn"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fn")], 4]],
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("hp"), sym("i64"), [sym("hp-get")]],
                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                    [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]]
                ],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [
                                sym("and"),
                                [sym("!="), sym("ns"), 0],
                                [sym("u>="), sym("obj"), sym("ns")],
                                [sym("u<"), sym("obj"), sym("hp")]
                            ],
                            [
                                sym("and"),
                                [sym("!="), sym("os"), 0],
                                [sym("u>="), sym("obj"), sym("os")],
                                [sym("u<"), sym("obj"), sym("ob")]
                            ]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tc_clean",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 208], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 200], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 320], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 400], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 65472], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 65496], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 69632], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 70040], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 70056], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 70064], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 122904], 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("tp"), 122984], 0]
                        ],
                        0,
                        1
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tc_snapshot",
            [[sym("tc"), sym("i64")], [sym("b"), sym("i64")], [sym("restore"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("restore"), 0],
                [
                    sym("progn"),
                    [sym("memcpy"), [sym("i64->ptr"), sym("b")], [sym("i64->ptr"), [sym("+"), sym("tc"), 122880]], 112],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("b"), 112]],
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 8]],
                        504
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("b"), 616]],
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 63392]],
                        32
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("b"), 648]],
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 65472]],
                        64
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("b"), 712]],
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]],
                        168
                    ]
                ],
                [
                    sym("progn"),
                    [sym("memcpy"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122880]], [sym("i64->ptr"), sym("b")], 112],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 8]],
                        [sym("i64->ptr"), [sym("+"), sym("b"), 112]],
                        504
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 63392]],
                        [sym("i64->ptr"), [sym("+"), sym("b"), 616]],
                        32
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 65472]],
                        [sym("i64->ptr"), [sym("+"), sym("b"), 648]],
                        64
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]],
                        [sym("i64->ptr"), [sym("+"), sym("b"), 712]],
                        168
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0, sym("tc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_cblk_alloc",
            [[sym("cls"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_cblk_lock"]],
                    [sym("fp"), sym("i64"), [sym("+"), [sym("sym-addr"), "acr_cblk_free"], [sym("shl"), sym("cls"), 3]]],
                    [
                        sym("gb"),
                        sym("i64"),
                        [sym("+"), [sym("sym-addr"), "acr_cblk_batches"], [sym("shl"), sym("cls"), 3]]
                    ],
                    [sym("bsz"), sym("i64"), [sym("shl"), [sym("+"), sym("cls"), 1], 6]],
                    [
                        sym("mslot"),
                        sym("i64"),
                        [sym("call"), "rt_acr_mag_slot", [sym("+"), 124128, [sym("shl"), sym("cls"), 4]]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("mslot"), 0],
                    [
                        sym("let"),
                        [[sym("mb"), sym("i64"), [sym("call"), "rt_acr_mag_pop", sym("mslot"), 0, 8, sym("lk"), sym("gb")]]],
                        [sym("if"), [sym("!="), sym("mb"), 0], [sym("ret"), sym("mb")]],
                        [
                            sym("let*"),
                            [
                                [sym("bp"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124640]],
                                [sym("p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("p"), 0],
                                    [
                                        sym("u>"),
                                        [sym("+"), sym("p"), sym("bsz")],
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 8]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, 262144, 3, 32802, -1, 0]]],
                                    [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], [sym("ret"), 0]],
                                    [sym("set!"), sym("p"), sym("m")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bp")], 8, [sym("+"), sym("m"), 262144]]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0, [sym("+"), sym("p"), sym("bsz")]],
                            [sym("ret"), sym("p")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("let"),
                    [[sym("gbk"), sym("i64"), [sym("call"), "rt_acr_glob_pop", sym("fp"), sym("gb"), 0, 8]]],
                    [
                        sym("if"),
                        [sym("!="), sym("gbk"), 0],
                        [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("gbk")]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("p"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_cblk_ptr"]], 0]
                        ],
                        [
                            sym("e"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_cblk_end"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("p"), 0], [sym("u>"), [sym("+"), sym("p"), sym("bsz")], sym("e")]],
                        [
                            sym("let"),
                            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, 1048576, 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0]]
                            ],
                            [sym("set!"), sym("p"), sym("m")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("sym-addr"), "acr_cblk_end"]],
                                0,
                                [sym("+"), sym("m"), 1048576]
                            ]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_cblk_ptr"]],
                        0,
                        [sym("+"), sym("p"), sym("bsz")]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                    [sym("ret"), sym("p")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_cblk_shrink",
            [[sym("b"), sym("i64")], [sym("ncls"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cls"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0]],
                    [sym("bp"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124640]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("bp"), 0], [sym(">="), sym("ncls"), sym("cls")]],
                    [sym("ret")]
                ],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0],
                        [sym("+"), sym("b"), [sym("shl"), [sym("+"), sym("cls"), 1], 6]]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("bp")],
                            0,
                            [sym("+"), sym("b"), [sym("shl"), [sym("+"), sym("ncls"), 1], 6]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("b")], 0, sym("ncls")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_cblk_free",
            [[sym("b"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cls"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0]],
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_cblk_lock"]],
                    [sym("fp"), sym("i64"), [sym("+"), [sym("sym-addr"), "acr_cblk_free"], [sym("shl"), sym("cls"), 3]]],
                    [
                        sym("mslot"),
                        sym("i64"),
                        [sym("call"), "rt_acr_mag_slot", [sym("+"), 124128, [sym("shl"), sym("cls"), 4]]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("mslot"), 0],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_acr_mag_push",
                            sym("mslot"),
                            sym("b"),
                            0,
                            8,
                            sym("lk"),
                            [sym("+"), [sym("sym-addr"), "acr_cblk_batches"], [sym("shl"), sym("cls"), 3]]
                        ],
                        [sym("ret")]
                    ]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("b")],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0, sym("b")],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_nz_range",
            [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0], [sym("c"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("if"),
                        [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8, 0], 0],
                        [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("c")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_snap_nnz",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [
                    sym("+"),
                    [
                        sym("+"),
                        [
                            sym("+"),
                            [sym("call"), "rt_acr_nz_range", [sym("+"), sym("tc"), 122880], 14],
                            [sym("call"), "rt_acr_nz_range", [sym("+"), sym("tc"), 8], 63]
                        ],
                        [
                            sym("+"),
                            [sym("call"), "rt_acr_nz_range", [sym("+"), sym("tc"), 63392], 4],
                            [sym("call"), "rt_acr_nz_range", [sym("+"), sym("tc"), 65472], 8]
                        ]
                    ],
                    [sym("call"), "rt_acr_nz_range", [sym("+"), sym("tc"), 69632], 21]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_spk_pack",
            [
                [sym("p"), sym("i64")],
                [sym("n"), sym("i64")],
                [sym("bm"), sym("i64")],
                [sym("bit0"), sym("i64")],
                [sym("d"), sym("i64")],
                [sym("lim"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("d"), 0], [sym("ret"), 0]],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0], [sym("q"), sym("i64"), sym("d")]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("let"),
                        [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8, 0]]],
                        [
                            sym("if"),
                            [sym("!="), sym("v"), 0],
                            [
                                sym("let*"),
                                [
                                    [sym("bit"), sym("i64"), [sym("+"), sym("bit0"), sym("i")]],
                                    [sym("wp"), sym("i64"), [sym("+"), sym("bm"), [sym("shl"), [sym("shr"), sym("bit"), 6], 3]]]
                                ],
                                [sym("if"), [sym("u>"), [sym("+"), sym("q"), 8], sym("lim")], [sym("ret"), 0]],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("wp")],
                                    0,
                                    [
                                        sym("or"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0],
                                        [sym("shl"), 1, [sym("and"), sym("bit"), 63]]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("q")], 0, sym("v")],
                                [sym("set!"), sym("q"), [sym("+"), sym("q"), 8]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("q")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_spk_unpack",
            [
                [sym("p"), sym("i64")],
                [sym("n"), sym("i64")],
                [sym("bm"), sym("i64")],
                [sym("bit0"), sym("i64")],
                [sym("q0"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0], [sym("q"), sym("i64"), sym("q0")]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("let"),
                        [[sym("bit"), sym("i64"), [sym("+"), sym("bit0"), sym("i")]]],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("and"),
                                    [
                                        sym("load"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("bm"), [sym("shl"), [sym("shr"), sym("bit"), 6], 3]]],
                                        0
                                    ],
                                    [sym("shl"), 1, [sym("and"), sym("bit"), 63]]
                                ],
                                0
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("storex"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("p")],
                                    sym("i"),
                                    8,
                                    0,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("q")], 0]
                                ],
                                [sym("set!"), sym("q"), [sym("+"), sym("q"), 8]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("q")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_snap_sparse",
            [
                [sym("tc"), sym("i64")],
                [sym("s"), sym("i64")],
                [sym("restore"), sym("i64")],
                [sym("lim"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("restore"), 0],
                [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("s")], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("s")], 8, 0],
                    [
                        sym("let*"),
                        [
                            [
                                sym("d0"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_acr_spk_pack",
                                    [sym("+"), sym("tc"), 122880],
                                    14,
                                    sym("s"),
                                    0,
                                    [sym("+"), sym("s"), 16],
                                    sym("lim")
                                ]
                            ],
                            [
                                sym("d1"),
                                sym("i64"),
                                [sym("call"), "rt_acr_spk_pack", [sym("+"), sym("tc"), 8], 63, sym("s"), 14, sym("d0"), sym("lim")]
                            ],
                            [
                                sym("d2"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_acr_spk_pack",
                                    [sym("+"), sym("tc"), 63392],
                                    4,
                                    sym("s"),
                                    77,
                                    sym("d1"),
                                    sym("lim")
                                ]
                            ],
                            [
                                sym("d3"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_acr_spk_pack",
                                    [sym("+"), sym("tc"), 65472],
                                    8,
                                    sym("s"),
                                    81,
                                    sym("d2"),
                                    sym("lim")
                                ]
                            ]
                        ],
                        [
                            sym("ret"),
                            [
                                sym("call"),
                                "rt_acr_spk_pack",
                                [sym("+"), sym("tc"), 69632],
                                21,
                                sym("s"),
                                89,
                                sym("d3"),
                                sym("lim")
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("q0"),
                        sym("i64"),
                        [
                            sym("call"),
                            "rt_acr_spk_unpack",
                            [sym("+"), sym("tc"), 122880],
                            14,
                            sym("s"),
                            0,
                            [sym("+"), sym("s"), 16]
                        ]
                    ],
                    [
                        sym("q1"),
                        sym("i64"),
                        [sym("call"), "rt_acr_spk_unpack", [sym("+"), sym("tc"), 8], 63, sym("s"), 14, sym("q0")]
                    ],
                    [
                        sym("q2"),
                        sym("i64"),
                        [sym("call"), "rt_acr_spk_unpack", [sym("+"), sym("tc"), 63392], 4, sym("s"), 77, sym("q1")]
                    ],
                    [
                        sym("q3"),
                        sym("i64"),
                        [sym("call"), "rt_acr_spk_unpack", [sym("+"), sym("tc"), 65472], 8, sym("s"), 81, sym("q2")]
                    ],
                    [
                        sym("q4"),
                        sym("i64"),
                        [sym("call"), "rt_acr_spk_unpack", [sym("+"), sym("tc"), 69632], 21, sym("s"), 89, sym("q3")]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0, sym("tc")],
                [sym("ret"), sym("q4")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_stk_detach",
            [[sym("act"), sym("i64")], [sym("atc"), sym("i64")], [sym("blk"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("stk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40]],
                    [
                        sym("top"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("+"), sym("stk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48]],
                            2560
                        ]
                    ],
                    [sym("srsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24]],
                    [sym("used"), sym("i64"), [sym("-"), sym("top"), sym("srsp")]],
                    [sym("prev"), sym("i64"), sym("srsp")],
                    [
                        sym("fp"),
                        sym("i64"),
                        [
                            sym("load"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("srsp"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 40, 0]]],
                            0
                        ]
                    ],
                    [
                        sym("sv"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122920]], 0]
                    ],
                    [
                        sym("cap"),
                        sym("i64"),
                        [sym("shl"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0], 1], 6]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24], 0],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("atc")], 128], 0]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("<="), sym("used"), 0],
                        [sym(">"), sym("used"), 4096],
                        [sym("!="), [sym("and"), sym("used"), 7], 0]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("u<"), sym("sv"), sym("srsp")], [sym("u>"), [sym("+"), sym("sv"), 48], sym("top")]],
                    [sym("ret"), 0]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("fp"), 0],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("fp"), 7], 0],
                            [sym("u<="), sym("fp"), sym("prev")],
                            [sym("u>"), [sym("+"), sym("fp"), 16], sym("top")]
                        ],
                        [sym("ret"), 0]
                    ],
                    [sym("set!"), sym("prev"), sym("fp")],
                    [sym("set!"), sym("fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0]]
                ],
                [
                    sym("if"),
                    [
                        sym("u>"),
                        [
                            sym("+"),
                            [sym("+"), 96, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16]],
                            sym("used")
                        ],
                        sym("cap")
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("soff"),
                            sym("i64"),
                            [
                                sym("+"),
                                64,
                                [sym("and"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16], 15], -16]
                            ]
                        ],
                        [
                            sym("send"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_snap_sparse",
                                sym("atc"),
                                [sym("+"), sym("blk"), sym("soff")],
                                0,
                                [sym("+"), sym("blk"), [sym("and"), [sym("-"), sym("cap"), sym("used")], -16]]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("send"), 0], [sym("ret"), 0]],
                    [
                        sym("let"),
                        [[sym("stoff"), sym("i64"), [sym("and"), [sym("+"), [sym("-"), sym("send"), sym("blk")], 15], -16]]],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("blk"), sym("stoff")]],
                            [sym("i64->ptr"), sym("srsp")],
                            sym("used")
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 32, sym("used")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40, sym("top")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 48, sym("soff")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 56, sym("stoff")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24, 1],
                        [
                            sym("call-void"),
                            "rt_acr_cblk_shrink",
                            sym("blk"),
                            [sym("shr"), [sym("-"), [sym("+"), sym("stoff"), sym("used")], 1], 6]
                        ],
                        [sym("ret"), 1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_snap_word",
            [[sym("s"), sym("i64")], [sym("idx"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0], [sym("q"), sym("i64"), [sym("+"), sym("s"), 16]]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("idx")],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [
                                sym("and"),
                                [
                                    sym("load"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("s"), [sym("shl"), [sym("shr"), sym("i"), 6], 3]]],
                                    0
                                ],
                                [sym("shl"), 1, [sym("and"), sym("i"), 63]]
                            ],
                            0
                        ],
                        [sym("set!"), sym("q"), [sym("+"), sym("q"), 8]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [
                            sym("and"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("s"), [sym("shl"), [sym("shr"), sym("idx"), 6], 3]]],
                                0
                            ],
                            [sym("shl"), 1, [sym("and"), sym("idx"), 63]]
                        ],
                        0
                    ],
                    [sym("ret"), 0]
                ],
                [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("q")], 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_stk_drop",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("blk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248]],
                    [
                        sym("sn"),
                        sym("i64"),
                        [sym("+"), sym("blk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 48]]
                    ],
                    [sym("os"), sym("i64"), [sym("call"), "rt_acr_snap_word", sym("sn"), 18]],
                    [sym("oe"), sym("i64"), [sym("call"), "rt_acr_snap_word", sym("sn"), 19]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                    [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 248, 0],
                [sym("call-void"), "rt_acr_cblk_free", sym("blk")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_stk_attach",
            [[sym("act"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("blk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248]],
                    [
                        sym("ntc"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_tc_oom"]], 0], 0],
                            [sym("call"), "rt_acr_tc_alloc"],
                            0
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ntc"), 0],
                    [sym("progn"), [sym("call-void"), "rt_acr_stk_drop", sym("act")], [sym("ret"), 0]]
                ],
                [
                    sym("let-mv"),
                    [
                        [sym("stk"), sym("i64")],
                        [sym("_tc0"), sym("i64")],
                        [sym("ns"), sym("i64")],
                        [sym("rb"), sym("i64")]
                    ],
                    [sym("call"), "rt_acr_alloc_actor_region"],
                    [
                        sym("if"),
                        [sym("=="), sym("stk"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_tc_put", sym("ntc")],
                            [sym("call-void"), "rt_acr_stk_drop", sym("act")],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48]],
                            [sym("top"), sym("i64"), [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 2560]],
                            [sym("used"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 32]],
                            [sym("otop"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40]],
                            [sym("ostk"), sym("i64"), [sym("-"), [sym("-"), sym("otop"), 2560], sym("ssz")]],
                            [sym("delta"), sym("i64"), [sym("-"), sym("top"), sym("otop")]],
                            [
                                sym("srsp"),
                                sym("i64"),
                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24], sym("delta")]
                            ],
                            [
                                sym("nsz"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                            ],
                            [sym("x64"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 1, 0]],
                            [sym("slot"), sym("i64"), [sym("+"), sym("srsp"), [sym("if"), [sym("!="), sym("x64"), 0], 40, 0]]]
                        ],
                        [sym("call-void"), "rt_acr_clear_tc", sym("ntc")],
                        [
                            sym("call"),
                            "rt_acr_snap_sparse",
                            sym("ntc"),
                            [sym("+"), sym("blk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 48]],
                            1,
                            0
                        ],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("-"), sym("top"), sym("used")]],
                            [
                                sym("i64->ptr"),
                                [sym("+"), sym("blk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 56]]
                            ],
                            sym("used")
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let"),
                                [[sym("ofp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]]],
                                [sym("if"), [sym("=="), sym("ofp"), 0], [sym("break")]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, [sym("+"), sym("ofp"), sym("delta")]],
                                [sym("set!"), sym("slot"), [sym("+"), sym("ofp"), sym("delta")]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("sv"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122920]], 0]
                                ],
                                [
                                    sym("mvm"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 224]], 0]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("ntc"), 122920]],
                                0,
                                [sym("+"), sym("sv"), sym("delta")]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("u>="), sym("mvm"), sym("ostk")], [sym("u<"), sym("mvm"), sym("otop")]],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("ntc"), 224]],
                                    0,
                                    [sym("+"), sym("mvm"), sym("delta")]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 16]], 0, sym("ns")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("ntc"), 24]],
                            0,
                            [sym("+"), sym("ns"), sym("nsz")]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 120]], 0, sym("rb")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("ntc"), 504]],
                            0,
                            [
                                sym("+"),
                                sym("stk"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_guard_bytes"]], 0]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("srsp"), [sym("if"), [sym("!="), sym("x64"), 0], 24, 80]]],
                            0,
                            sym("ns")
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("srsp"), [sym("if"), [sym("!="), sym("x64"), 0], 16, 72]]],
                            0,
                            [sym("+"), sym("ns"), sym("nsz")]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 24, sym("srsp")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 40, sym("stk")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 32, sym("ntc")],
                        [sym("ret"), 1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_sarg_try_inline",
            [[sym("args"), sym("val")]],
            sym("->"),
            [sym("i64"), sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("aw"), sym("i64"), [sym("val->i64"), sym("args")]]],
                [sym("if"), [sym("=="), sym("aw"), 7], [sym("ret"), 0, 0, 0]],
                [sym("if"), [sym("!="), [sym("and"), sym("aw"), 7], 1], [sym("ret"), -1, 0, 0]],
                [
                    sym("let*"),
                    [
                        [sym("true_w"), sym("i64"), [sym("val->i64"), [sym("true")]]],
                        [sym("a0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("aw"), 1]], 8]],
                        [sym("tl1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("aw"), 1]], 16]],
                        [sym("w0"), sym("i64"), 0],
                        [sym("p0"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), [sym("and"), sym("a0"), 7], 0],
                            [sym("=="), [sym("and"), sym("a0"), 7], 3],
                            [sym("=="), sym("a0"), 7],
                            [sym("=="), sym("a0"), sym("true_w")]
                        ],
                        [sym("set!"), sym("w0"), [sym("if"), [sym("=="), sym("a0"), sym("true_w")], 6, sym("a0")]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("and"), sym("a0"), 7], 5],
                                [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("a0"), 5]], 0], 248],
                                    72
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("set!"), sym("w0"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("a0"), 5]], 8]],
                                [sym("set!"), sym("p0"), 4]
                            ],
                            [sym("ret"), -1, 0, 0]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("tl1"), 7], [sym("ret"), [sym("or"), 1, sym("p0")], sym("w0"), 0]],
                    [sym("if"), [sym("!="), [sym("and"), sym("tl1"), 7], 1], [sym("ret"), -1, 0, 0]],
                    [
                        sym("let"),
                        [
                            [
                                sym("tl2"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("tl1"), 1]], 16]
                            ]
                        ],
                        [sym("if"), [sym("!="), sym("tl2"), 7], [sym("ret"), -1, 0, 0]],
                        [
                            sym("let"),
                            [
                                [sym("a1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("tl1"), 1]], 8]],
                                [sym("w1"), sym("i64"), 0],
                                [sym("p1"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("and"), sym("a1"), 7], 0],
                                    [sym("=="), [sym("and"), sym("a1"), 7], 3],
                                    [sym("=="), sym("a1"), 7],
                                    [sym("=="), sym("a1"), sym("true_w")]
                                ],
                                [sym("set!"), sym("w1"), [sym("if"), [sym("=="), sym("a1"), sym("true_w")], 6, sym("a1")]],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), [sym("and"), sym("a1"), 7], 5],
                                        [
                                            sym("=="),
                                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("a1"), 5]], 0], 248],
                                            72
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("w1"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("a1"), 5]], 8]],
                                        [sym("set!"), sym("p1"), 8]
                                    ],
                                    [sym("ret"), -1, 0, 0]
                                ]
                            ],
                            [sym("ret"), [sym("or"), [sym("or"), 2, sym("p0")], sym("p1")], sym("w0"), sym("w1")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_sarg_compact",
            [[sym("m"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("u<="), sym("m"), 15], [sym("ret"), sym("m")]],
            [
                sym("let*"),
                [
                    [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16]],
                    [sym("plen"), sym("i64"), [sym("and"), sym("fl"), 4294967295]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("shr"), sym("fl"), 32], 0], [sym("u>"), sym("plen"), 232]],
                    [sym("ret"), sym("m")]
                ],
                [
                    sym("let"),
                    [
                        [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_sarg_lock"]],
                        [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_sarg_free"]],
                        [sym("slot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124048]],
                        [sym("c"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("slot"), 0],
                        [
                            sym("set!"),
                            sym("c"),
                            [
                                sym("call"),
                                "rt_acr_mag_pop",
                                sym("slot"),
                                0,
                                16,
                                sym("lk"),
                                [sym("sym-addr"), "acr_sarg_batches"]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("c"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_spin_lock", sym("lk")],
                            [
                                sym("set!"),
                                sym("c"),
                                [sym("call"), "rt_acr_glob_pop", sym("fp"), [sym("sym-addr"), "acr_sarg_batches"], 0, 16]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("c"), 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("p"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sarg_ptr"]], 0]
                                        ],
                                        [
                                            sym("e"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sarg_end"]], 0]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("p"), 0], [sym("u>"), [sym("+"), sym("p"), 256], sym("e")]],
                                        [
                                            sym("let"),
                                            [[sym("nm"), sym("i64"), [sym("sys"), sym("mmap"), 0, 1048576, 3, 34, -1, 0]]],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("<="), sym("nm"), 0], [sym("u>"), sym("nm"), -4096]],
                                                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("m")]]
                                            ],
                                            [sym("set!"), sym("p"), sym("nm")],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("sym-addr"), "acr_sarg_end"]],
                                                0,
                                                [sym("+"), sym("nm"), 1048576]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("sym-addr"), "acr_sarg_ptr"]],
                                        0,
                                        [sym("+"), sym("p"), 256]
                                    ],
                                    [sym("set!"), sym("c"), sym("p")]
                                ]
                            ],
                            [sym("call-void"), "rt_spin_unlock", sym("lk")]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c")], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c")], 8, 256],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c")], 16, sym("fl")],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("c"), 24]],
                        [sym("i64->ptr"), [sym("+"), sym("m"), 24]],
                        sym("plen")
                    ],
                    [sym("call-void"), "rt_w2p_msg_free", sym("m")],
                    [sym("ret"), sym("c")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_sarg_free",
            [[sym("m"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("u<="), sym("m"), 15], [sym("ret")]],
            [
                sym("if"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 8], 256],
                [sym("tailcall"), "rt_w2p_msg_free", sym("m")]
            ],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_sarg_lock"]],
                    [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_sarg_free"]],
                    [sym("slot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124048]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("slot"), 0],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_acr_mag_push",
                            sym("slot"),
                            sym("m"),
                            0,
                            16,
                            sym("lk"),
                            [sym("sym-addr"), "acr_sarg_batches"]
                        ],
                        [sym("ret")]
                    ]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("m")],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0, sym("m")],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_mag_slot",
            [[sym("off"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("w"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("w"), 0], [sym("ret"), 0]],
                [sym("ret"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48], sym("off")]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_mag_pop",
            [
                [sym("slot"), sym("i64")],
                [sym("link"), sym("i64")],
                [sym("blink"), sym("i64")],
                [sym("glock"), sym("i64")],
                [sym("gbatch"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]]],
                [
                    sym("if"),
                    [sym("!="), sym("h"), 0],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("slot")],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("h"), sym("link")]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("slot")],
                            8,
                            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8], 1]
                        ],
                        [sym("ret"), sym("h")]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("gbatch")], 0], 0],
                [sym("ret"), 0]
            ],
            [sym("call-void"), "rt_spin_lock", sym("glock")],
            [
                sym("let"),
                [[sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("gbatch")], 0]]],
                [
                    sym("if"),
                    [sym("!="), sym("b"), 0],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("gbatch")],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), sym("blink")]], 0]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("gbatch"), [sym("sym-addr"), "acr_slab_batches"]],
                            [sym("call-void"), "rt_acr_slab_warm_add_locked", -32]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("glock")],
                [sym("if"), [sym("=="), sym("b"), 0], [sym("ret"), 0]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("slot")],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), sym("link")]], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8, 31],
                [sym("ret"), sym("b")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_mag_push",
            [
                [sym("slot"), sym("i64")],
                [sym("node"), sym("i64")],
                [sym("link"), sym("i64")],
                [sym("blink"), sym("i64")],
                [sym("glock"), sym("i64")],
                [sym("gbatch"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("node"), sym("link")]],
                0,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, sym("node")],
            [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8], 1]]],
                [
                    sym("if"),
                    [sym("<"), sym("c"), 64],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8, sym("c")],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("last"), sym("i64"), sym("node")], [sym("i"), sym("i64"), 1]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), 32],
                        [
                            sym("set!"),
                            sym("last"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("last"), sym("link")]], 0]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("slot")],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("last"), sym("link")]], 0]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8, 32],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("last"), sym("link")]], 0, 0],
                    [sym("call-void"), "rt_spin_lock", sym("glock")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("node"), sym("blink")]],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("gbatch")], 0]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("gbatch")], 0, sym("node")],
                    [
                        sym("if"),
                        [sym("=="), sym("gbatch"), [sym("sym-addr"), "acr_slab_batches"]],
                        [sym("call-void"), "rt_acr_slab_warm_add_locked", 32]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("glock")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_desc_alloc",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_desc_lock"]],
                    [sym("pp"), sym("i64"), [sym("sym-addr"), "acr_desc_ptr"]],
                    [sym("pe"), sym("i64"), [sym("sym-addr"), "acr_desc_end"]],
                    [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_desc_free"]],
                    [sym("slot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124032]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("slot"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("mp"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_acr_mag_pop",
                                    sym("slot"),
                                    160,
                                    168,
                                    sym("lk"),
                                    [sym("sym-addr"), "acr_desc_batches"]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("mp"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_clear_desc", sym("mp")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mp")], 208, 1],
                                [sym("ret"), sym("mp")]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("let"),
                    [
                        [
                            sym("free"),
                            sym("i64"),
                            [sym("call"), "rt_acr_glob_pop", sym("fp"), [sym("sym-addr"), "acr_desc_batches"], 160, 168]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("free"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("call-void"), "rt_acr_clear_desc", sym("free")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("free")], 208, 1],
                            [sym("ret"), sym("free")]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pp")], 0]],
                        [sym("e"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pe")], 0]],
                        [sym("want"), sym("i64"), [sym("if"), [sym("!="), sym("slot"), 0], 8192, 256]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("p"), 0], [sym("u>"), [sym("+"), sym("p"), sym("want")], sym("e")]],
                        [
                            sym("let"),
                            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, 1048576, 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), 0]]
                            ],
                            [sym("set!"), sym("p"), sym("m")],
                            [sym("set!"), sym("e"), [sym("+"), sym("m"), 1048576]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pe")], 0, sym("e")]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pp")], 0, [sym("+"), sym("p"), sym("want")]],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                    [
                        sym("if"),
                        [sym("!="), sym("slot"), 0],
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), 1]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), 32],
                                [
                                    sym("let"),
                                    [[sym("d"), sym("i64"), [sym("+"), sym("p"), [sym("*"), sym("i"), 256]]]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("d")],
                                        160,
                                        [sym("if"), [sym("<"), sym("i"), 31], [sym("+"), sym("d"), 256], 0]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, [sym("+"), sym("p"), 256]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 8, 31]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 208, 1],
                    [sym("ret"), sym("p")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_desc_recycle",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_desc_lock"]],
                    [sym("fp"), sym("i64"), [sym("sym-addr"), "acr_desc_free"]],
                    [sym("slot"), sym("i64"), [sym("call"), "rt_acr_mag_slot", 124032]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("slot"), 0],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_acr_mag_push",
                            sym("slot"),
                            sym("act"),
                            160,
                            168,
                            sym("lk"),
                            [sym("sym-addr"), "acr_desc_batches"]
                        ],
                        [sym("ret")]
                    ]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("act")],
                    160,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0, sym("act")],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tbl_ensure",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tp"), sym("i64"), [sym("sym-addr"), "acr_tbl_ptr"]],
                    [sym("tbl"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0]]
                ],
                [sym("if"), [sym("!="), sym("tbl"), 0], [sym("ret"), sym("tbl")]],
                [
                    sym("let"),
                    [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_tbl_lock"]]],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [sym("set!"), sym("tbl"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0]],
                    [
                        sym("if"),
                        [sym("!="), sym("tbl"), 0],
                        [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("tbl")]]
                    ],
                    [
                        sym("let"),
                        [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, 540672, 3, 34, -1, 0]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                [sym("call-void"), "rt_gc_oom"],
                                [sym("ret"), 0]
                            ]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("tp")], 0, sym("m")],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                        [sym("ret"), sym("m")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tbl_insert",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tbl"), sym("i64"), [sym("call"), "rt_acr_tbl_ensure"]]],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret")]],
                [
                    sym("let*"),
                    [
                        [
                            sym("lid"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0], 4294967295]
                        ],
                        [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 65535]],
                        [
                            sym("lk"),
                            sym("i64"),
                            [sym("+"), [sym("+"), sym("tbl"), 524288], [sym("shl"), [sym("and"), sym("bkt"), 255], 6]]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [
                        sym("let"),
                        [[sym("bkts"), sym("ptr"), [sym("i64->ptr"), sym("tbl")]]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("act")],
                            160,
                            [sym("loadx"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0]
                        ],
                        [sym("storex"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0, sym("act")]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tbl_lookup",
            [[sym("local_id"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("local_id"), 1],
                [
                    sym("let"),
                    [
                        [
                            sym("main"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_main_act"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("main"), 0],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("main")], 208, 1]
                    ],
                    [sym("ret"), sym("main")]
                ]
            ],
            [
                sym("let"),
                [
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tbl_ptr"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("lid"), sym("i64"), [sym("and"), sym("local_id"), 4294967295]],
                        [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 65535]],
                        [
                            sym("lk"),
                            sym("i64"),
                            [sym("+"), [sym("+"), sym("tbl"), 524288], [sym("shl"), [sym("and"), sym("bkt"), 255], 6]]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [
                        sym("let"),
                        [
                            [
                                sym("cur"),
                                sym("i64"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("tbl")], sym("bkt"), 8, 0]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], sym("lid")],
                                [
                                    sym("progn"),
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 208, 1],
                                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    [sym("ret"), sym("cur")]
                                ]
                            ],
                            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 160]]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tbl_unlink",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tbl"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tbl_ptr"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret")]],
                [
                    sym("let*"),
                    [
                        [
                            sym("lid"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0], 4294967295]
                        ],
                        [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 65535]],
                        [
                            sym("lk"),
                            sym("i64"),
                            [sym("+"), [sym("+"), sym("tbl"), 524288], [sym("shl"), [sym("and"), sym("bkt"), 255], 6]]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [
                        sym("let"),
                        [
                            [
                                sym("cur"),
                                sym("i64"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("tbl")], sym("bkt"), 8, 0]
                            ],
                            [sym("prev"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("let"),
                                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 160]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("cur"), sym("act")],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("prev"), 0],
                                            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("tbl")], sym("bkt"), 8, 0, sym("nxt")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 160, sym("nxt")]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 160, 0],
                                        [sym("break")]
                                    ]
                                ],
                                [sym("set!"), sym("prev"), sym("cur")],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_runq_push_locked",
            [[sym("w"), sym("i64")], [sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wp"), sym("ptr"), [sym("i64->ptr"), sym("w")]],
                    [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]
                ],
                [sym("store"), sym("i64"), sym("ap"), 56, 0],
                [sym("store"), sym("i64"), sym("wp"), 152, [sym("+"), [sym("load"), sym("i64"), sym("wp"), 152], 1]],
                [
                    sym("let"),
                    [[sym("tl"), sym("i64"), [sym("load"), sym("i64"), sym("wp"), 16]]],
                    [
                        sym("if"),
                        [sym("=="), sym("tl"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("wp"), 8, sym("act")],
                            [sym("store"), sym("i64"), sym("wp"), 16, sym("act")]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 56, sym("act")],
                            [sym("store"), sym("i64"), sym("wp"), 16, sym("act")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_theap_up",
            [[sym("h"), sym("i64")], [sym("i"), sym("i64")], [sym("dl"), sym("i64")], [sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("h")]], [sym("j"), sym("i64"), sym("i")]],
                [
                    sym("while"),
                    [sym(">"), sym("j"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("p"), sym("i64"), [sym("shr"), [sym("-"), sym("j"), 1], 1]],
                            [sym("pdl"), sym("i64"), [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("p"), 1], 8, 16]]
                        ],
                        [sym("if"), [sym("<="), sym("pdl"), sym("dl")], [sym("break")]],
                        [
                            sym("let"),
                            [[sym("pact"), sym("i64"), [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("p"), 1], 8, 24]]],
                            [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1], 8, 16, sym("pdl")],
                            [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1], 8, 24, sym("pact")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pact")], 136, sym("j")]
                        ],
                        [sym("set!"), sym("j"), sym("p")]
                    ]
                ],
                [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1], 8, 16, sym("dl")],
                [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1], 8, 24, sym("act")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 136, sym("j")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_theap_down",
            [[sym("h"), sym("i64")], [sym("i"), sym("i64")], [sym("dl"), sym("i64")], [sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("h")]],
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0]],
                    [sym("j"), sym("i64"), sym("i")]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("c"), sym("i64"), [sym("+"), [sym("shl"), sym("j"), 1], 1]]],
                        [sym("if"), [sym(">="), sym("c"), sym("n")], [sym("break")]],
                        [
                            sym("let"),
                            [[sym("cdl"), sym("i64"), [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("c"), 1], 8, 16]]],
                            [
                                sym("if"),
                                [sym("<"), [sym("+"), sym("c"), 1], sym("n")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("c2dl"),
                                            sym("i64"),
                                            [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), [sym("+"), sym("c"), 1], 1], 8, 16]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("c2dl"), sym("cdl")],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]],
                                            [sym("set!"), sym("cdl"), sym("c2dl")]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym(">="), sym("cdl"), sym("dl")], [sym("break")]],
                            [
                                sym("let"),
                                [[sym("cact"), sym("i64"), [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("c"), 1], 8, 24]]],
                                [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1], 8, 16, sym("cdl")],
                                [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1], 8, 24, sym("cact")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cact")], 136, sym("j")]
                            ],
                            [sym("set!"), sym("j"), sym("c")]
                        ]
                    ]
                ],
                [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1], 8, 16, sym("dl")],
                [sym("storex"), sym("i64"), sym("hp"), [sym("shl"), sym("j"), 1], 8, 24, sym("act")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 136, sym("j")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_theap_delete",
            [[sym("h"), sym("i64")], [sym("i"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("h")]],
                    [sym("last"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("hp"), 0], 1]]
                ],
                [sym("store"), sym("i64"), sym("hp"), 0, sym("last")],
                [
                    sym("if"),
                    [sym("!="), sym("i"), sym("last")],
                    [
                        sym("let"),
                        [
                            [sym("ldl"), sym("i64"), [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("last"), 1], 8, 16]],
                            [
                                sym("lact"),
                                sym("i64"),
                                [sym("loadx"), sym("i64"), sym("hp"), [sym("shl"), sym("last"), 1], 8, 24]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">"), sym("i"), 0],
                                [
                                    sym("<"),
                                    sym("ldl"),
                                    [
                                        sym("loadx"),
                                        sym("i64"),
                                        sym("hp"),
                                        [sym("shl"), [sym("shr"), [sym("-"), sym("i"), 1], 1], 1],
                                        8,
                                        16
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_acr_theap_up", sym("h"), sym("i"), sym("ldl"), sym("lact")],
                            [sym("call-void"), "rt_acr_theap_down", sym("h"), sym("i"), sym("ldl"), sym("lact")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_timer_insert_locked",
            [[sym("w"), sym("i64")], [sym("act"), sym("i64")], [sym("dl"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("h"), 0],
                        [
                            sym(">="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 8]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("ocap"),
                                sym("i64"),
                                [sym("if"), [sym("=="), sym("h"), 0], 0, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 8]]
                            ],
                            [sym("obytes"), sym("i64"), [sym("+"), [sym("shl"), sym("ocap"), 4], 16]],
                            [
                                sym("nbytes"),
                                sym("i64"),
                                [sym("if"), [sym("=="), sym("h"), 0], 4096, [sym("shl"), sym("obytes"), 1]]
                            ],
                            [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, 34, -1, 0]]
                        ],
                        [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [sym("!="), sym("h"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("m")],
                                    [sym("i64->ptr"), sym("h")],
                                    [sym("+"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0], 4], 16]
                                ],
                                [sym("sys-void"), sym("munmap"), sym("h"), sym("obytes")]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("m")],
                            8,
                            [sym("-"), [sym("shr"), sym("nbytes"), 4], 1]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 24, sym("m")],
                        [sym("set!"), sym("h"), sym("m")]
                    ]
                ],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 208, 1],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 144, 1],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("h")], 0, [sym("+"), sym("n"), 1]],
                    [sym("call-void"), "rt_acr_theap_up", sym("h"), sym("n"), sym("dl"), sym("act")]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_timer_update_locked",
            [[sym("w"), sym("i64")], [sym("act"), sym("i64")], [sym("dl"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24]],
                    [sym("i"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 136]],
                    [
                        sym("old"),
                        sym("i64"),
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("h")], [sym("shl"), sym("i"), 1], 8, 16]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("dl"), sym("old")],
                    [sym("call-void"), "rt_acr_theap_up", sym("h"), sym("i"), sym("dl"), sym("act")],
                    [sym("call-void"), "rt_acr_theap_down", sym("h"), sym("i"), sym("dl"), sym("act")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_timer_remove_locked",
            [[sym("w"), sym("i64")], [sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144], 0],
                [sym("ret")]
            ],
            [
                sym("let*"),
                [
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24]],
                    [sym("i"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 136]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("h"), 0],
                        [sym("u>="), sym("i"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("h")], 0]],
                        [
                            sym("!="),
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("h")], [sym("shl"), sym("i"), 1], 8, 24],
                            sym("act")
                        ]
                    ],
                    [sym("progn"), [sym("sys-void"), sym("exit_group"), 125], [sym("ret")]]
                ],
                [sym("call-void"), "rt_acr_theap_delete", sym("h"), sym("i")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 144, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 136, 0],
                [sym("call-void"), "rt_acr_desc_release", sym("act")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_runq_dec_locked",
            [[sym("w"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("l"),
                        sym("i64"),
                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 152], sym("n")]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 152, sym("l")],
                [
                    sym("if"),
                    [sym("=="), sym("l"), 0],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("w")],
                        160,
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 160], 1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_pop_ready",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wp"), sym("ptr"), [sym("i64->ptr"), sym("w")]],
                    [sym("sim"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sim"), 0],
                    [
                        sym("let"),
                        [[sym("act"), sym("i64"), [sym("load"), sym("i64"), sym("wp"), 80]]],
                        [
                            sym("if"),
                            [sym("!="), sym("act"), 0],
                            [sym("store"), sym("i64"), sym("wp"), 80, 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("act"), [sym("load"), sym("i64"), sym("wp"), 8]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("act"), 0],
                                    [
                                        sym("let"),
                                        [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 56]]],
                                        [sym("store"), sym("i64"), sym("wp"), 8, sym("nxt")],
                                        [sym("store"), sym("i64"), sym("wp"), 152, [sym("-"), [sym("load"), sym("i64"), sym("wp"), 152], 1]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("load"), sym("i64"), sym("wp"), 152], 0],
                                            [
                                                sym("store-rel"),
                                                sym("i64"),
                                                sym("wp"),
                                                160,
                                                [sym("+"), [sym("load"), sym("i64"), sym("wp"), 160], 1]
                                            ]
                                        ],
                                        [sym("if"), [sym("=="), sym("nxt"), 0], [sym("store"), sym("i64"), sym("wp"), 16, 0]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("act"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 1]
                            ]
                        ],
                        [sym("ret"), sym("act")]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("rn"), sym("i64"), [sym("load"), sym("i64"), sym("wp"), 80]]],
                    [
                        sym("if"),
                        [sym("!="), sym("rn"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("wp"), 80, 0],
                            [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rn")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("head"), sym("i64"), [sym("load"), sym("i64"), sym("wp"), 8]]],
                    [sym("if"), [sym("=="), sym("head"), 0], [sym("ret"), 0]],
                    [
                        sym("let"),
                        [[sym("qlen"), sym("i64"), 0], [sym("cur"), sym("i64"), sym("head")]],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [sym("set!"), sym("qlen"), [sym("+"), sym("qlen"), 1]],
                            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56]]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("pick"), sym("i64"), [sym("urem"), [sym("call"), "rt_acr_sim_rand"], sym("qlen")]],
                                [sym("prev"), sym("i64"), 0]
                            ],
                            [sym("set!"), sym("cur"), sym("head")],
                            [
                                sym("while"),
                                [sym(">"), sym("pick"), 0],
                                [sym("set!"), sym("prev"), sym("cur")],
                                [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56]],
                                [sym("set!"), sym("pick"), [sym("-"), sym("pick"), 1]]
                            ],
                            [
                                sym("let"),
                                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("prev"), 0],
                                    [sym("store"), sym("i64"), sym("wp"), 8, sym("nxt")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 56, sym("nxt")]
                                ],
                                [sym("store"), sym("i64"), sym("wp"), 152, [sym("-"), [sym("load"), sym("i64"), sym("wp"), 152], 1]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("wp"), 152], 0],
                                    [
                                        sym("store-rel"),
                                        sym("i64"),
                                        sym("wp"),
                                        160,
                                        [sym("+"), [sym("load"), sym("i64"), sym("wp"), 160], 1]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("wp"), 16], sym("cur")],
                                    [sym("store"), sym("i64"), sym("wp"), 16, sym("prev")]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16, 1],
                                [sym("ret"), sym("cur")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_wake_sleeping_peer",
            [[sym("skip_w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [[sym("ql"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("skip_w")], 152]]],
                [sym("if"), [sym("<="), sym("ql"), 0], [sym("ret")]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("ql"), 2],
                        [sym("or"), [sym("<"), sym("ql"), 256], [sym("!="), [sym("and"), sym("ql"), 255], 0]]
                    ],
                    [
                        sym("progn"),
                        [sym("fence")],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0],
                                0
                            ],
                            [sym("ret")]
                        ]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_acr_signal_sleeping_peer", sym("skip_w")]
        ],
        [
            sym("routine"),
            "rt_acr_wake_sleeping_peer_io",
            [[sym("w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [[sym("ql"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 152]]],
                [sym("if"), [sym("<="), sym("ql"), 0], [sym("ret")]],
                [sym("fence")],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0],
                        0
                    ],
                    [sym("tailcall"), "rt_acr_signal_sleeping_peer", sym("w")]
                ],
                [sym("if"), [sym("<="), sym("ql"), 1], [sym("ret")]]
            ],
            [
                sym("let"),
                [
                    [sym("ep"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 160]],
                    [
                        sym("slot"),
                        sym("i64"),
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48], 124120]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("ep"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, sym("ep")],
                        [sym("ret")]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_acr_wake_sleeping_peer", sym("w")]
        ],
        [
            sym("routine"),
            "rt_acr_signal_sleeping_peer",
            [[sym("skip_w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("nw"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0]
                    ]
                ],
                [sym("if"), [sym("<="), sym("nw"), 1], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [
                            sym("warr"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("warr"), 0], [sym("ret")]],
                    [sym("fence")],
                    [
                        sym("let"),
                        [
                            [sym("base_id"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("skip_w")], 72]],
                            [sym("k"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), [sym("-"), sym("nw"), 1]],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("pid"),
                                        sym("i64"),
                                        [sym("urem"), [sym("+"), [sym("+"), sym("base_id"), 1], sym("k")], sym("nw")]
                                    ],
                                    [sym("peer"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("pid"), 192]]],
                                    [sym("wk"), sym("i64"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("peer")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("wk"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_acr_signal_worker", sym("peer"), sym("wk")], [sym("ret")]]
                                ]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_peer_runnext_locked",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("nw"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0]
                    ],
                    [
                        sym("warr"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                    ],
                    [sym("k"), sym("i64"), 0]
                ],
                [sym("if"), [sym("or"), [sym("<="), sym("nw"), 1], [sym("=="), sym("warr"), 0]], [sym("ret"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("nw")],
                    [
                        sym("let"),
                        [[sym("peer"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("k"), 192]]]],
                        [
                            sym("if"),
                            [sym("!="), sym("peer"), sym("w")],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_lock", sym("peer")],
                                [
                                    sym("let"),
                                    [[sym("rn"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 80]]],
                                    [sym("call-void"), "rt_spin_unlock", sym("peer")],
                                    [sym("if"), [sym("!="), sym("rn"), 0], [sym("ret"), 1]]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rn_tag",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [
                    sym("or"),
                    [
                        sym("shl"),
                        [
                            sym("+"),
                            [sym("shl"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 144], 7],
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 120]
                        ],
                        1
                    ],
                    1
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_try_steal",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0],
                    0
                ],
                [sym("ret"), 0]
            ],
            [
                sym("let"),
                [
                    [
                        sym("nw_s"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0]
                    ]
                ],
                [sym("if"), [sym("<="), sym("nw_s"), 1], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72]],
                        [
                            sym("warr_s"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                        ],
                        [sym("stc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48]],
                        [sym("seen"), sym("i64"), 0],
                        [sym("k"), sym("i64"), 0]
                    ],
                    [sym("if"), [sym("=="), sym("warr_s"), 0], [sym("ret"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), [sym("-"), sym("nw_s"), 1]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("vid"),
                                    sym("i64"),
                                    [sym("urem"), [sym("+"), [sym("+"), sym("wid"), 1], sym("k")], sym("nw_s")]
                                ],
                                [sym("victim"), sym("i64"), [sym("+"), sym("warr_s"), [sym("*"), sym("vid"), 192]]],
                                [sym("vlen"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 152]],
                                [
                                    sym("vrn_h"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym(">"), sym("vlen"), 0],
                                        0,
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 80]
                                    ]
                                ],
                                [sym("snap"), sym("i64"), [sym("+"), [sym("+"), sym("stc"), 123008], [sym("shl"), sym("vid"), 4]]],
                                [sym("go"), sym("i64"), [sym("if"), [sym(">="), sym("vlen"), 256], 1, 0]]
                            ],
                            [sym("if"), [sym(">"), sym("vlen"), 0], [sym("set!"), sym("seen"), [sym("or"), sym("seen"), 1]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 176], 0],
                                [sym("set!"), sym("seen"), [sym("or"), sym("seen"), 2]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("or"), [sym(">"), sym("vlen"), 0], [sym("!="), sym("vrn_h"), 0]],
                                    [sym("=="), sym("go"), 0]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("tag"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym(">"), sym("vlen"), 0],
                                                [sym("shl"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 160], 1],
                                                [sym("call"), "rt_acr_rn_tag", sym("victim")]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("tag"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("snap")], 0]],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 0, sym("tag")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8, 0],
                                            [sym("if"), [sym("!="), sym("vrn_h"), 0], [sym("set!"), sym("seen"), [sym("or"), sym("seen"), 2]]]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("now"), sym("i64"), [sym("call"), "rt_acr_clock_now", sym("stc")]],
                                                [sym("t0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8]]
                                            ],
                                            [sym("set!"), sym("seen"), [sym("or"), sym("seen"), 1]],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("t0"), 0],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("snap")],
                                                    8,
                                                    [sym("if"), [sym("=="), sym("now"), 0], 1, sym("now")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("<"), sym("now"), sym("t0")],
                                                        [sym(">="), [sym("-"), sym("now"), sym("t0")], 200000]
                                                    ],
                                                    [sym("set!"), sym("go"), 1]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("go"), 0],
                                    [
                                        sym("or"),
                                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 8], 0],
                                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 80], 0]
                                    ],
                                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 0], 0]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("old_lk"), sym("i64")], [sym("got_lk"), sym("b1")]],
                                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("victim")], 0, 0, 1],
                                    [
                                        sym("if"),
                                        sym("got_lk"),
                                        [
                                            sym("let*"),
                                            [
                                                [sym("cur"), sym("i64"), 0],
                                                [sym("prev"), sym("i64"), 0],
                                                [
                                                    sym("want"),
                                                    sym("i64"),
                                                    [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("victim")], 152], 1]
                                                ],
                                                [
                                                    sym("lim"),
                                                    sym("i64"),
                                                    [
                                                        sym("if"),
                                                        [sym("<"), sym("want"), 1],
                                                        1,
                                                        [sym("if"), [sym(">"), sym("want"), 32], 32, sym("want")]
                                                    ]
                                                ],
                                                [sym("got"), sym("i64"), 0],
                                                [sym("scanned"), sym("i64"), 0],
                                                [sym("first"), sym("i64"), 0],
                                                [sym("last"), sym("i64"), 0]
                                            ],
                                            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("victim")], 8]],
                                            [
                                                sym("while"),
                                                [
                                                    sym("and"),
                                                    [sym("!="), sym("cur"), 0],
                                                    [sym("<"), sym("got"), sym("lim")],
                                                    [sym("<"), sym("scanned"), 64]
                                                ],
                                                [
                                                    sym("let"),
                                                    [[sym("vnxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56]]],
                                                    [sym("set!"), sym("scanned"), [sym("+"), sym("scanned"), 1]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], 0],
                                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 144], 0]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("prev"), 0],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("victim")], 8, sym("vnxt")],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 56, sym("vnxt")]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("vnxt"), 0],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("victim")], 16, sym("prev")]
                                                            ],
                                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8, sym("wid")],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("first"), 0],
                                                                [sym("set!"), sym("first"), sym("cur")],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("last")], 56, sym("cur")]
                                                            ],
                                                            [sym("set!"), sym("last"), sym("cur")],
                                                            [sym("set!"), sym("got"), [sym("+"), sym("got"), 1]]
                                                        ],
                                                        [sym("set!"), sym("prev"), sym("cur")]
                                                    ],
                                                    [sym("set!"), sym("cur"), sym("vnxt")]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym(">"), sym("got"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_acr_runq_dec_locked", sym("victim"), sym("got")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("last")], 56, 0],
                                                    [sym("call-void"), "rt_spin_unlock", sym("victim")],
                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("victim")], 56, [sym("-"), 0, sym("got")]],
                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56, sym("got")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("first")], 16, 1],
                                                    [
                                                        sym("let"),
                                                        [[sym("rest"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("first")], 56]]],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("first")], 56, 0],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("rest"), 0],
                                                            [
                                                                sym("progn"),
                                                                [sym("call-void"), "rt_spin_lock", sym("w")],
                                                                [
                                                                    sym("while"),
                                                                    [sym("!="), sym("rest"), 0],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("rn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rest")], 56]]],
                                                                        [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rest")],
                                                                        [sym("set!"), sym("rest"), sym("rn")]
                                                                    ]
                                                                ],
                                                                [sym("call-void"), "rt_spin_unlock", sym("w")],
                                                                [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("ret"), sym("first")]
                                                ],
                                                [
                                                    sym("let"),
                                                    [[sym("vrn"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("victim")], 80]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("!="), sym("vrn"), 0],
                                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vrn")], 16], 0],
                                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vrn")], 144], 0],
                                                            [
                                                                sym("=="),
                                                                [sym("call"), "rt_acr_rn_tag", sym("victim")],
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("snap")], 0]
                                                            ]
                                                        ],
                                                        [
                                                            sym("let-mv"),
                                                            [[sym("_old_rn"), sym("i64")], [sym("rn_ok"), sym("b1")]],
                                                            [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("victim")], 80, sym("vrn"), 0],
                                                            [
                                                                sym("if"),
                                                                sym("rn_ok"),
                                                                [
                                                                    sym("progn"),
                                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("vrn")], 8, sym("wid")],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("vrn")], 56, 0],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("vrn")], 16, 1],
                                                                    [sym("call-void"), "rt_spin_unlock", sym("victim")],
                                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("victim")], 56, -1],
                                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56, 1],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("snap")], 8, 0],
                                                                    [sym("ret"), sym("vrn")]
                                                                ],
                                                                [sym("call-void"), "rt_spin_unlock", sym("victim")]
                                                            ]
                                                        ],
                                                        [sym("call-void"), "rt_spin_unlock", sym("victim")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 168, sym("seen")],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_claim_worker_wake_ex",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("wp"), sym("ptr"), [sym("i64->ptr"), sym("w")]],
                    [sym("sf"), sym("i64"), [sym("load-acq"), sym("i64"), sym("wp"), 176]]
                ],
                [sym("if"), [sym("=="), sym("sf"), 0], [sym("ret"), 0]],
                [
                    sym("if"),
                    [sym("=="), sym("sf"), 1],
                    [
                        sym("let-mv"),
                        [[sym("_old"), sym("i64")], [sym("claimed"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("wp"), 176, 1, 0],
                        [
                            sym("if"),
                            sym("claimed"),
                            [sym("progn"), [sym("xadd"), sym("i64"), sym("wp"), 32, 1], [sym("ret"), 1]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sf"), 2],
                    [
                        sym("let-mv"),
                        [[sym("_old2"), sym("i64")], [sym("claimed2"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("wp"), 176, 2, 0],
                        [
                            sym("if"),
                            sym("claimed2"),
                            [sym("progn"), [sym("xadd"), sym("i64"), sym("wp"), 32, 1], [sym("ret"), 2]]
                        ]
                    ]
                ]
            ],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_acr_claim_worker_wake",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("k"), sym("i64"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]],
                [sym("ret"), [sym("if"), [sym("!="), sym("k"), 0], 1, 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_shard_has_waiters",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("shs"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("shs"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72]],
                        [
                            sym("nsh"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("wid"), 0], [sym(">="), sym("wid"), sym("nsh")]],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("sh"), sym("i64"), [sym("+"), sym("shs"), [sym("shl"), sym("wid"), 7]]]],
                        [
                            sym("ret"),
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 32], 0],
                                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sh")], 48], 0]
                                ],
                                1,
                                0
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reactor_kick_worker",
            [[sym("w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("shs"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("shs"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72]],
                        [
                            sym("nsh"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_nwshards"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("wid"), 0], [sym(">="), sym("wid"), sym("nsh")]],
                        [sym("ret")]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("evfd"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("shs"), [sym("shl"), sym("wid"), 7]]],
                                    16
                                ]
                            ],
                            [sym("one"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("evfd"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("one")], 0, 1],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), [sym("sys"), sym("write"), sym("evfd"), sym("one"), 8]]],
                                    [
                                        sym("while"),
                                        [sym("=="), sym("rc"), -4],
                                        [sym("set!"), sym("rc"), [sym("sys"), sym("write"), sym("evfd"), sym("one"), 8]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_signal_worker",
            [[sym("w"), sym("i64")], [sym("kind"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("kind"), 1],
                [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 32], 129, 1, 0, 0, 0],
                [sym("if"), [sym("=="), sym("kind"), 2], [sym("call-void"), "rt_acr_reactor_kick_worker", sym("w")]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_wake_local_io",
            [
                [sym("w"), sym("i64")],
                [sym("wid"), sym("i64")],
                [sym("act"), sym("i64")],
                [sym("waiter"), sym("i64")],
                [sym("take"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_spin_lock", sym("w")],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8], sym("wid")],
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16], 5]
                ],
                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("w")], [sym("ret"), 0]]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("waiter")], 56, 1],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216, 1],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
            [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("act")],
                16,
                [sym("if"), [sym("!="), sym("take"), 0], 1, 0]
            ],
            [
                sym("if"),
                [sym("=="), sym("take"), 0],
                [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("w")],
            [sym("ret"), [sym("if"), [sym("!="), sym("take"), 0], 2, 1]]
        ],
        [
            sym("routine"),
            "rt_acr_wake_batch_on_worker",
            [[sym("w"), sym("i64")], [sym("wlist"), sym("i64")], [sym("take_first"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("warr"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                    ],
                    [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72]],
                    [sym("first_act"), sym("i64"), 0],
                    [sym("pushed_w"), sym("i64"), 0],
                    [sym("cur"), sym("i64"), sym("wlist")],
                    [sym("rest_head"), sym("i64"), 0],
                    [sym("rest_tail"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("w")],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 40]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("act"), 0],
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8], sym("wid")],
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16], 5]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("take"),
                                        sym("i64"),
                                        [sym("if"), [sym("and"), [sym("=="), sym("first_act"), 0], [sym("!="), sym("take_first"), 0]], 1, 0]
                                    ]
                                ],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56, 1],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216, 1],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, sym("take")],
                                [
                                    sym("if"),
                                    [sym("!="), sym("take"), 0],
                                    [sym("set!"), sym("first_act"), sym("act")],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                        [sym("set!"), sym("pushed_w"), 1]
                                    ]
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, 0],
                                [
                                    sym("if"),
                                    [sym("=="), sym("rest_tail"), 0],
                                    [sym("set!"), sym("rest_head"), sym("cur")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rest_tail")], 0, sym("cur")]
                                ],
                                [sym("set!"), sym("rest_tail"), sym("cur")]
                            ]
                        ],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("w")],
                [sym("set!"), sym("cur"), sym("rest_head")],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 40]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("act"), 0],
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8], sym("wid")]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("local"),
                                        sym("i64"),
                                        [
                                            sym("call"),
                                            "rt_acr_wake_local_io",
                                            sym("w"),
                                            sym("wid"),
                                            sym("act"),
                                            sym("cur"),
                                            [sym("if"), [sym("=="), sym("first_act"), 0], sym("take_first"), 0]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("local"), 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("local"), 2],
                                            [sym("set!"), sym("first_act"), sym("act")],
                                            [sym("set!"), sym("pushed_w"), 1]
                                        ],
                                        [sym("set!"), sym("cur"), sym("nxt")],
                                        [sym("continue")]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("act"), 0],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 208, 1]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, 0],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 56, 1],
                        [
                            sym("if"),
                            [sym("!="), sym("act"), 0],
                            [
                                sym("let"),
                                [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]]],
                                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216, 1],
                                [
                                    sym("let"),
                                    [[sym("widx"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8]]],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("widx"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                            [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 216], 129, 1, 0, 0, 0]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("ow"), sym("i64"), 0],
                                                [sym("taken"), sym("i64"), 0],
                                                [sym("need_wake"), sym("i64"), 0],
                                                [sym("wake_peer"), sym("i64"), 0]
                                            ],
                                            [
                                                sym("while"),
                                                [sym("=="), 1, 1],
                                                [sym("set!"), sym("ow"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192]]],
                                                [sym("call-void"), "rt_spin_lock", sym("ow")],
                                                [
                                                    sym("let"),
                                                    [[sym("widx2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8]]],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("widx2"), sym("widx")],
                                                        [
                                                            sym("progn"),
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16], 5],
                                                                [
                                                                    sym("progn"),
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("and"),
                                                                            [sym("!="), sym("ow"), sym("w")],
                                                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144], 0]
                                                                        ],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 8, sym("wid")],
                                                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("ow")], 56, -1],
                                                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56, 1],
                                                                            [sym("call-void"), "rt_spin_unlock", sym("ow")],
                                                                            [sym("set!"), sym("ow"), sym("w")],
                                                                            [sym("call-void"), "rt_spin_lock", sym("ow")]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("and"),
                                                                            [sym("=="), sym("ow"), sym("w")],
                                                                            [sym("!="), sym("take_first"), 0],
                                                                            [sym("=="), sym("first_act"), 0]
                                                                        ],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 1],
                                                                            [sym("set!"), sym("first_act"), sym("act")],
                                                                            [sym("set!"), sym("taken"), 1]
                                                                        ],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0],
                                                                            [sym("call-void"), "rt_acr_runq_push_locked", sym("ow"), sym("act")],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("=="), sym("ow"), sym("w")],
                                                                                [sym("set!"), sym("pushed_w"), 1],
                                                                                [
                                                                                    sym("progn"),
                                                                                    [sym("set!"), sym("wake_peer"), 1],
                                                                                    [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("ow")]],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [
                                                                                            sym("and"),
                                                                                            [sym("!="), sym("need_wake"), 0],
                                                                                            [
                                                                                                sym("=="),
                                                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ow")], 8],
                                                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ow")], 16]
                                                                                            ]
                                                                                        ],
                                                                                        [sym("set!"), sym("wake_peer"), 0]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [sym("call-void"), "rt_spin_unlock", sym("ow")],
                                                            [sym("break")]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [sym("call-void"), "rt_spin_unlock", sym("ow")],
                                                            [sym("set!"), sym("widx"), sym("widx2")],
                                                            [sym("if"), [sym("<"), sym("widx"), 0], [sym("break")]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("need_wake"), 0],
                                                [sym("call-void"), "rt_acr_signal_worker", sym("ow"), sym("need_wake")]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("wake_peer"), 0],
                                                [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("ow")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("!="), sym("act"), 0], [sym("call-void"), "rt_acr_desc_release", sym("act")]],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("pushed_w"), 0],
                    [sym("call-void"), "rt_acr_wake_sleeping_peer_io", sym("w")]
                ],
                [sym("ret"), sym("first_act")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_no_thp_main",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("linux-kernel"),
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 123000]],
                        0,
                        1
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [
                                sym("=="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0],
                                0
                            ],
                            [sym("!="), [sym("tc-load"), sym("sandbox")], 2]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                                [
                                    sym("rb"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0]
                                ],
                                [
                                    sym("re"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]], 0]
                                ],
                                [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                                [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                                [sym("as"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                                [sym("ae"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("rb"), 0],
                                    [sym("=="), sym("rb"), sym("ns")],
                                    [sym("u>"), sym("re"), sym("rb")]
                                ],
                                [sym("sys-void"), sym("madvise"), sym("rb"), [sym("-"), sym("re"), sym("rb")], 15]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("as"), 1], 0],
                                [
                                    sym("let*"),
                                    [
                                        [sym("sb"), sym("i64"), [sym("and"), sym("as"), -2]],
                                        [sym("rr"), sym("i64"), [sym("-"), sym("ae"), sym("sb")]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("rr"), 0]],
                                        [sym("sys-void"), sym("madvise"), sym("os"), sym("rr"), 15]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("sb"), 0], [sym("u>"), sym("rr"), 0]],
                                        [sym("sys-void"), sym("madvise"), sym("sb"), sym("rr"), 15]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                                    [sym("sys-void"), sym("madvise"), sym("os"), [sym("-"), sym("oe"), sym("os")], 15]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_ensure_main",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("mp"), sym("i64"), [sym("sym-addr"), "acr_main_act"]],
                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("mp")], 0]]
                ],
                [sym("if"), [sym("!="), sym("cur"), 0], [sym("ret"), sym("cur")]],
                [
                    sym("let"),
                    [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_main_lock"]]],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("mp")], 0]],
                    [
                        sym("if"),
                        [sym("!="), sym("cur"), 0],
                        [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret"), sym("cur")]]
                    ],
                    [
                        sym("let"),
                        [[sym("act"), sym("i64"), [sym("call"), "rt_acr_desc_alloc"]]],
                        [
                            sym("if"),
                            [sym("=="), sym("act"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                [sym("call-void"), "rt_gc_oom"],
                                [sym("ret"), 0]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]],
                            [sym("store"), sym("i64"), sym("ap"), 0, 1],
                            [sym("store"), sym("i64"), sym("ap"), 8, -1],
                            [sym("store"), sym("i64"), sym("ap"), 16, 7],
                            [sym("store"), sym("i64"), sym("ap"), 32, 0],
                            [sym("store-rel"), sym("i64"), sym("ap"), 88, 1],
                            [sym("store"), sym("val"), sym("ap"), 104, [None]]
                        ],
                        [
                            sym("let"),
                            [[sym("tk"), sym("i64"), [sym("tc-load"), sym("thread-kind")]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("tk"), 4294967295], 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("nid"),
                                            sym("i64"),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                                        ]
                                    ],
                                    [sym("tc-store"), sym("thread-kind"), [sym("or"), [sym("shl"), sym("nid"), 32], 1]]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_acr_tbl_insert", sym("act")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mp")], 0, sym("act")],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                        [sym("call-void"), "rt_acr_no_thp_main"],
                        [sym("ret"), sym("act")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_current_actor",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                [sym("if"), [sym("!="), sym("act"), 0], [sym("ret"), sym("act")]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0], 0],
                        [
                            sym("and"),
                            [sym("!="), [sym("tc-load"), sym("thread-kind")], 0],
                            [sym("!="), [sym("and"), [sym("tc-load"), sym("thread-kind")], 4294967295], 1]
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_actor"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("tailcall"), "rt_acr_ensure_main"]
            ]
        ]
    ]

# Return Alien-S v2 routines for message delivery, off-stack reaping, worker scheduling loop,
# lazy scheduler startup, green-actor entry/catch, and preemption slow path.
# local
def xa_acr_rt_sched_routines():
    return [
        [
            sym("routine"),
            "rt_acr_pool_pop",
            [[sym("w"), sym("i64")], [sym("ssz"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_spin_lock", sym("w")],
            [
                sym("let"),
                [[sym("phead"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 128]]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("phead"), 0],
                        [
                            sym("=="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122960]], 0],
                            sym("ssz")
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("pcnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 136]]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("w")],
                            128,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122944]], 0]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("pcnt"), 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 136, [sym("-"), sym("pcnt"), 1]]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("w")],
                        [
                            sym("ret"),
                            sym("phead"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122952]], 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122968]], 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("phead"), 122976]], 0]
                        ]
                    ]
                ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("w")],
            [sym("ret"), 0, 0, 0, 0]
        ],
        [
            sym("routine"),
            "rt_acr_init_tc",
            [[sym("act"), sym("i64")], [sym("w"), sym("i64")], [sym("ns"), sym("i64")], [sym("rb"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]],
                    [sym("stk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40]],
                    [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48]],
                    [
                        sym("slab_on"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0]
                    ],
                    [
                        sym("top"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), sym("slab_on"), 0],
                            sym("tc"),
                            [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 2560]
                        ]
                    ],
                    [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
                    [
                        sym("nsz"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                    ],
                    [
                        sym("guard_off"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_guard_bytes"]], 0]
                    ],
                    [
                        sym("nid"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63392]], 0, 0],
                [sym("store"), sym("i64"), sym("tp"), 0, sym("tc")],
                [
                    sym("store"),
                    sym("i64"),
                    sym("tp"),
                    8,
                    [
                        sym("or"),
                        [sym("shl"), sym("nid"), 32],
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0], 4294967295]
                    ]
                ],
                [sym("store"), sym("i64"), sym("tp"), 16, sym("ns")],
                [sym("store"), sym("i64"), sym("tp"), 24, [sym("+"), sym("ns"), sym("nsz")]],
                [sym("store"), sym("i64"), sym("tp"), 32, sym("nsz")],
                [sym("store"), sym("i64"), sym("tp"), 80, sym("nsz")],
                [sym("store"), sym("i64"), sym("tp"), 120, sym("rb")],
                [sym("store"), sym("i64"), sym("tp"), 136, 512],
                [sym("store"), sym("val"), sym("tp"), 232, [None]],
                [sym("store"), sym("val"), sym("tp"), 240, [None]],
                [sym("store"), sym("val"), sym("tp"), 248, [None]],
                [sym("store"), sym("val"), sym("tp"), 256, [None]],
                [sym("store"), sym("i64"), sym("tp"), 272, 1],
                [sym("store"), sym("i64"), sym("tp"), 504, [sym("+"), sym("stk"), sym("guard_off")]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 122880]],
                    0,
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slice_budget"]], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0, sym("act")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0, sym("w")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122912]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122920]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122936]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122944]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122952]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122960]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122968]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122976]], 0, 0],
                [
                    sym("ret"),
                    [
                        sym("call"),
                        "rt_acr_ctx_init_frame",
                        sym("top"),
                        [sym("sym-addr"), "rt_acr_actor_entry"],
                        sym("ns"),
                        [sym("+"), sym("ns"), sym("nsz")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_deliver_msg",
            [[sym("act"), sym("i64")], [sym("payload"), sym("i64")], [sym("immediate"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]],
                    [sym("notify"), sym("i64"), 0],
                    [sym("can_direct"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 1], 0],
                    [sym("call-void"), "rt_spin_lock", sym("mlk")]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 88], 0],
                    [sym("progn"), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0], [sym("ret"), 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168]],
                        [
                            sym("plen"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 112], 0],
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 224],
                                0
                            ]
                        ],
                        [
                            sym("mcap"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_max_mbox"]], 0]
                        ],
                        [sym("tot"), sym("i64"), [sym("+"), sym("mlen"), sym("plen")]]
                    ],
                    [
                        sym("if"),
                        [sym(">="), [sym("+"), sym("tot"), 1], sym("mcap")],
                        [
                            sym("let"),
                            [[sym("dlen"), sym("i64"), 0]],
                            [
                                sym("if"),
                                [sym("<"), sym("tot"), sym("mcap")],
                                [
                                    sym("let"),
                                    [[sym("btc0"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("btc0"), 0],
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc0"), 122960]], 0], 0]
                                        ],
                                        [sym("set!"), sym("dlen"), 1]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym(">="), [sym("+"), sym("tot"), sym("dlen")], sym("mcap")],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0],
                                    [sym("ret"), -1]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("immediate"), 1],
                            [sym("=="), sym("mlen"), 0],
                            [sym("=="), sym("plen"), 0],
                            [sym(">"), sym("mcap"), 1],
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16], 4],
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128], -2]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("cur_tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                [
                                    sym("cur_act"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122888]], 0]
                                ],
                                [
                                    sym("cur_w"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122896]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("cur_act"), 0],
                                    [sym("!="), sym("cur_w"), 0],
                                    [
                                        sym("=="),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8],
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72]
                                    ],
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80], 0],
                                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 8], 0],
                                    [
                                        sym("=="),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0],
                                        0
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("btc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("btc"), 0],
                                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24], 0],
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248], 0],
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960]], 0], 0]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("btc"), 122960]],
                                                0,
                                                [sym("xor"), sym("payload"), 3]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("old_rn"),
                                                        sym("i64"),
                                                        [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80, sym("act")]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("old_rn"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_spin_lock", sym("cur_w")],
                                                        [sym("call-void"), "rt_acr_runq_push_locked", sym("cur_w"), sym("old_rn")],
                                                        [sym("call-void"), "rt_spin_unlock", sym("cur_w")]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("wake_i"),
                                                        sym("i64"),
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [
                                                                    sym("=="),
                                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0],
                                                                    0
                                                                ],
                                                                [
                                                                    sym("!="),
                                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0],
                                                                    0
                                                                ]
                                                            ],
                                                            1,
                                                            0
                                                        ]
                                                    ]
                                                ],
                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("wake_i"), 0],
                                                    [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]
                                                ],
                                                [sym("ret"), 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("immediate"), 1], [sym("=="), sym("mlen"), 0]],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200, [sym("xor"), sym("payload"), 3]],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("plen"), 0], [sym(">"), sym("mcap"), 1]],
                                [sym("set!"), sym("can_direct"), 1]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("tl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 80]],
                                [sym("msg"), sym("i64"), sym("payload")],
                                [sym("append_node"), sym("i64"), 1]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("immediate"), 1],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("wi"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [sym("!="), sym("tl"), 0],
                                                    [
                                                        sym("!="),
                                                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tl")], 16], [sym("shl"), 1, 59]],
                                                        0
                                                    ]
                                                ],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tl")], 32],
                                                256
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("wi"), 256],
                                        [
                                            sym("progn"),
                                            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("tl")], sym("wi"), 8, 40, sym("payload")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 32, [sym("+"), sym("wi"), 1]],
                                            [sym("set!"), sym("append_node"), 0]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("msg"), [sym("call"), "rt_w2p_msg_alloc", 0]],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("msg"), 0],
                                                [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("mlk")], [sym("ret"), -2]]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 16, [sym("shl"), 1, 59]],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 24, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 32, 1],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 40, sym("payload")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("immediate"), 2],
                                    [
                                        sym("let"),
                                        [
                                            [sym("c0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("payload")], 0]],
                                            [sym("c1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("payload")], 8]],
                                            [
                                                sym("wi"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("!="), sym("tl"), 0],
                                                        [
                                                            sym("!="),
                                                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tl")], 16], [sym("shl"), 1, 59]],
                                                            0
                                                        ]
                                                    ],
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tl")], 32],
                                                    256
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("<="), sym("wi"), 253],
                                            [
                                                sym("progn"),
                                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("tl")], sym("wi"), 8, 40, 4],
                                                [
                                                    sym("storex"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("tl")],
                                                    [sym("+"), sym("wi"), 1],
                                                    8,
                                                    40,
                                                    sym("c0")
                                                ],
                                                [
                                                    sym("storex"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("tl")],
                                                    [sym("+"), sym("wi"), 2],
                                                    8,
                                                    40,
                                                    sym("c1")
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 32, [sym("+"), sym("wi"), 3]],
                                                [sym("set!"), sym("append_node"), 0]
                                            ],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("msg"), [sym("call"), "rt_w2p_msg_alloc", 0]],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("msg"), 0],
                                                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("mlk")], [sym("ret"), -2]]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 16, [sym("shl"), 1, 59]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 24, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 32, 3],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 40, 4],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 48, sym("c0")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 56, sym("c1")]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("append_node"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 0, 0],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("tl"), 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 72, sym("msg")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 0, sym("msg")]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 80, sym("msg")]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("notify"), [sym("if"), [sym("=="), sym("mlen"), 0], 1, 0]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 168, [sym("+"), sym("mlen"), 1]]
                ],
                [
                    sym("if"),
                    [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 8], 0],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("!="), sym("notify"), 0],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 152, 1]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("notify"), 0],
                                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 120], 0]
                            ],
                            [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 152], 129, 1, 0, 0, 0]
                        ],
                        [sym("ret"), 1]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16], 4],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("mlk")], [sym("ret"), 1]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("widx"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8]],
                        [
                            sym("warr"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                        ],
                        [sym("cur_tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [
                            sym("cur_act"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122888]], 0]
                        ],
                        [
                            sym("cur_w"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122896]], 0]
                        ],
                        [sym("w"), sym("i64"), 0],
                        [sym("need_wake"), sym("i64"), 0],
                        [sym("wake_peer"), sym("i64"), 0],
                        [sym("wake_idle"), sym("i64"), 0],
                        [sym("handoff"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("cur_act"), 0],
                            [sym("!="), sym("cur_w"), 0],
                            [sym("=="), sym("widx"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72]],
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128], -2],
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80], 0],
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 8], 0],
                            [
                                sym("=="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0],
                                0
                            ]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0],
                            [
                                sym("if"),
                                [sym("!="), sym("can_direct"), 0],
                                [
                                    sym("let"),
                                    [[sym("btc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("btc"), 0],
                                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24], 0],
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248], 0],
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960]], 0], 0]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("btc"), 122960]],
                                                0,
                                                [sym("xor"), sym("payload"), 3]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 168, 0]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56, 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("old_rn"),
                                        sym("i64"),
                                        [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80, sym("act")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("old_rn"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_spin_lock", sym("cur_w")],
                                        [sym("call-void"), "rt_acr_runq_push_locked", sym("cur_w"), sym("old_rn")],
                                        [sym("call-void"), "rt_spin_unlock", sym("cur_w")]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("wake_i"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [
                                                    sym("=="),
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0],
                                                    0
                                                ],
                                                [
                                                    sym("!="),
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0],
                                                    0
                                                ]
                                            ],
                                            1,
                                            0
                                        ]
                                    ]
                                ],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0],
                                [
                                    sym("if"),
                                    [sym("!="), sym("wake_i"), 0],
                                    [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]
                                ],
                                [sym("ret"), 1]
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [sym("set!"), sym("w"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192]]],
                        [sym("call-void"), "rt_spin_lock", sym("w")],
                        [
                            sym("let"),
                            [[sym("widx2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 8]]],
                            [
                                sym("if"),
                                [sym("=="), sym("widx2"), sym("widx")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("timed"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [
                                                    sym("or"),
                                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144], 0],
                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128], -2]
                                                ],
                                                1,
                                                0
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("timed"), 0],
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16], 4]
                                        ],
                                        [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16], 4],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0],
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("!="), sym("can_direct"), 0], [sym("=="), sym("timed"), 0]],
                                                [
                                                    sym("let"),
                                                    [[sym("btc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("!="), sym("btc"), 0],
                                                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24], 0],
                                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248], 0],
                                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("btc"), 122960]], 0], 0]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [
                                                                sym("store"),
                                                                sym("i64"),
                                                                [sym("i64->ptr"), [sym("+"), sym("btc"), 122960]],
                                                                0,
                                                                [sym("xor"), sym("payload"), 3]
                                                            ],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 168, 0]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [sym("!="), sym("cur_act"), 0],
                                                    [sym("!="), sym("cur_w"), 0],
                                                    [sym("=="), sym("timed"), 0],
                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 80], 0],
                                                    [
                                                        sym("=="),
                                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0],
                                                        0
                                                    ]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("w"), sym("cur_w")],
                                                        [
                                                            sym("progn"),
                                                            [
                                                                sym("store-rel"),
                                                                sym("i64"),
                                                                [sym("i64->ptr"), sym("act")],
                                                                8,
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72]
                                                            ],
                                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56, -1],
                                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 56, 1],
                                                            [sym("call-void"), "rt_spin_unlock", sym("w")],
                                                            [sym("set!"), sym("w"), sym("cur_w")],
                                                            [sym("call-void"), "rt_spin_lock", sym("w")]
                                                        ]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56, 0],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("old_next"),
                                                                sym("i64"),
                                                                [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 80, sym("act")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("old_next"), 0],
                                                            [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("old_next")]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8], 0],
                                                        [sym("set!"), sym("wake_peer"), 1],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [
                                                                    sym("!="),
                                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0],
                                                                    0
                                                                ],
                                                                [
                                                                    sym("=="),
                                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0],
                                                                    0
                                                                ]
                                                            ],
                                                            [sym("set!"), sym("wake_idle"), 1]
                                                        ]
                                                    ],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 0, 0],
                                                    [sym("set!"), sym("handoff"), 1]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("nwk"),
                                                                sym("i64"),
                                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [sym("=="), sym("w"), sym("cur_w")],
                                                                [sym("!="), sym("cur_act"), 0],
                                                                [sym(">"), sym("nwk"), 1],
                                                                [sym("=="), sym("timed"), 0]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("cidx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72]],
                                                                    [
                                                                        sym("oidx"),
                                                                        sym("i64"),
                                                                        [
                                                                            sym("urem"),
                                                                            [
                                                                                sym("+"),
                                                                                [sym("+"), sym("cidx"), 1],
                                                                                [
                                                                                    sym("urem"),
                                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0],
                                                                                    [sym("-"), sym("nwk"), 1]
                                                                                ]
                                                                            ],
                                                                            sym("nwk")
                                                                        ]
                                                                    ],
                                                                    [sym("ow"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("oidx"), 192]]]
                                                                ],
                                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 8, sym("oidx")],
                                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56, -1],
                                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("ow")], 56, 1],
                                                                [sym("call-void"), "rt_spin_unlock", sym("w")],
                                                                [sym("set!"), sym("w"), sym("ow")],
                                                                [sym("call-void"), "rt_spin_lock", sym("w")]
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("!="),
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8],
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]
                                                        ],
                                                        [sym("set!"), sym("wake_peer"), 1]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("w"), sym("cur_w")],
                                                        [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("handoff"), 0], [sym("call-void"), "rt_spin_unlock", sym("w")]],
                                    [sym("break")]
                                ],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_spin_unlock", sym("w")],
                                    [sym("set!"), sym("widx"), sym("widx2")]
                                ]
                            ]
                        ]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("need_wake"), 0],
                        [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), sym("wake_peer"), 0],
                            [sym("and"), [sym("=="), sym("handoff"), 0], [sym("=="), sym("need_wake"), 0]]
                        ],
                        [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("wake_idle"), 0],
                        [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("w")]
                    ],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_finish_handoff",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("w"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("w"), 0],
                    [
                        sym("let"),
                        [[sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 96]]],
                        [
                            sym("if"),
                            [sym("!="), sym("prev"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96, 0],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 64, 0]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_try_recv_handoff",
            [[sym("act"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("w"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0]
                    ],
                    [sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("w"), 0],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("mlk")], [sym("ret"), 0]]
                ],
                [
                    sym("let"),
                    [[sym("streak"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym(">="), sym("streak"), 64],
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80], 0],
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2],
                            [
                                sym(">"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0]
                            ]
                        ],
                        [sym("progn"), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0], [sym("ret"), 0]]
                    ],
                    [
                        sym("let"),
                        [[sym("next"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 80, 0]]],
                        [
                            sym("if"),
                            [sym("=="), sym("next"), 0],
                            [sym("progn"), [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0], [sym("ret"), 0]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 24], 0],
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 32], 0]
                            ],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 80, sym("next")],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0],
                                [sym("ret"), 0]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("ntc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 32]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122896]], 0, sym("w")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("act")],
                                120,
                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 120], 1]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 4],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("next")], 16, 1],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122912]], 0, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122928]], 0, 0],
                            [
                                sym("if"),
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("next")], 192], 2],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122880]], 0, 0]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88, sym("next")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96, sym("act")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120, [sym("+"), sym("streak"), 1]],
                            [
                                sym("call-void"),
                                "rt_acr_ctx_switch",
                                [sym("+"), sym("act"), 24],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 24],
                                sym("ntc")
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("w2"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("w2"), 0],
                                    [
                                        sym("let"),
                                        [[sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w2")], 96]]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("prev"), 0],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w2")], 96, 0],
                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 64, 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("ret"), 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_decode_local_down",
            [[sym("word"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("lid"), sym("i64"), [sym("shr"), sym("word"), 4]],
                    [sym("err_bit"), sym("i64"), [sym("and"), [sym("shr"), sym("word"), 3], 1]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("p"), 0],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [None]]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0, 4168],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, sym("lid")],
                [
                    sym("let"),
                    [
                        [sym("pid_val"), sym("val"), [sym("i64->val"), [sym("or"), sym("p"), 5]]],
                        [
                            sym("dn_w"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sym_down"]], 0]
                        ],
                        [
                            sym("rsn_addr"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("err_bit"), 0],
                                [sym("sym-addr"), "acr_sym_normal"],
                                [sym("sym-addr"), "acr_sym_error"]
                            ]
                        ],
                        [sym("rsn_w"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("dn_w"), 0],
                        [
                            sym("progn"),
                            [
                                sym("set!"),
                                sym("dn_w"),
                                [sym("val->i64"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_down"]]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("dn_w"), 7], 3],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sym_down"]], 0, sym("dn_w")]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("rsn_w"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("rsn_addr")], 0]],
                    [
                        sym("if"),
                        [sym("=="), sym("rsn_w"), 0],
                        [
                            sym("progn"),
                            [
                                sym("set!"),
                                sym("rsn_w"),
                                [
                                    sym("val->i64"),
                                    [
                                        sym("call"),
                                        "rt_b_string_to_symbol",
                                        [
                                            sym("if"),
                                            [sym("=="), sym("err_bit"), 0],
                                            [sym("data"), "acr_d_sym_normal"],
                                            [sym("data"), "acr_d_sym_error"]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("rsn_w"), 7], 3],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rsn_addr")], 0, sym("rsn_w")]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("tail1"), sym("val"), [sym("call"), "rt_b_cons", [sym("i64->val"), sym("rsn_w")], [None]]],
                            [sym("tail2"), sym("val"), [sym("call"), "rt_b_cons", sym("pid_val"), sym("tail1")]]
                        ],
                        [sym("ret"), [sym("call"), "rt_b_cons", [sym("i64->val"), sym("dn_w")], sym("tail2")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_deliver_local_down",
            [
                [sym("w"), sym("i64")],
                [sym("wid"), sym("i64")],
                [sym("raw_pid"), sym("i64")],
                [sym("is_err"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cached"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104]],
                    [
                        sym("borrowed"),
                        sym("b1"),
                        [
                            sym("and"),
                            [sym("!="), sym("cached"), 0],
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 112], sym("wid")],
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cached")], 88], 0]
                        ]
                    ],
                    [
                        sym("wact"),
                        sym("i64"),
                        [sym("if"), sym("borrowed"), sym("cached"), [sym("call"), "rt_acr_tbl_lookup", sym("wid")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("wact"), 0],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("wact")], 88], 0],
                            [
                                sym("if"),
                                [sym("=="), [sym("shr"), sym("raw_pid"), 32], 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("packed"),
                                            sym("i64"),
                                            [
                                                sym("or"),
                                                [sym("shl"), sym("raw_pid"), 4],
                                                [sym("or"), [sym("if"), [sym("=="), sym("is_err"), 0], 0, 8], 2]
                                            ]
                                        ]
                                    ],
                                    [sym("call"), "rt_acr_deliver_msg", sym("wact"), sym("packed"), 1]
                                ],
                                [
                                    sym("let"),
                                    [[sym("enc"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("enc"), 0],
                                        [
                                            sym("let"),
                                            [
                                                [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("enc"), 24]]],
                                                [
                                                    sym("msg"),
                                                    sym("i64"),
                                                    [
                                                        sym("val->i64"),
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("is_err"), 0],
                                                            [sym("data"), "acr_d_down_normal"],
                                                            [sym("data"), "acr_d_down_error"]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [sym("memcpy"), sym("p"), [sym("i64->ptr"), sym("msg")], 32],
                                            [sym("store"), sym("i64"), sym("p"), 12, sym("raw_pid")],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("is_err"), 0],
                                                [sym("store"), sym("i8"), sym("p"), 32, [sym("trunc"), sym("i8"), 0]]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("enc")],
                                                16,
                                                [sym("if"), [sym("=="), sym("is_err"), 0], 33, 32]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("<="), [sym("call"), "rt_acr_deliver_msg", sym("wact"), sym("enc"), 0], 0],
                                                [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("not"), sym("borrowed")], [sym("call-void"), "rt_acr_desc_release", sym("wact")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reap_actor",
            [[sym("w"), sym("i64")], [sym("act"), sym("i64")], [sym("is_err"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40]],
                    [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48]],
                    [sym("atc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]],
                    [
                        sym("saved_ns"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("atc"), 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122968]], 0],
                            0
                        ]
                    ],
                    [
                        sym("saved_rb"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("atc"), 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122976]], 0],
                            0
                        ]
                    ],
                    [
                        sym("pcap"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0]
                    ],
                    [
                        sym("cur_stk_sz"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]], 0]
                    ],
                    [sym("pooled"), sym("i64"), 0],
                    [sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]],
                    [sym("mons"), sym("i64"), 0],
                    [sym("imon"), sym("i64"), 0],
                    [sym("mhead"), sym("i64"), 0],
                    [sym("amsg"), sym("i64"), 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 24, 0],
                [
                    sym("let"),
                    [[sym("pblk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248]]],
                    [
                        sym("if"),
                        [sym("!="), sym("pblk"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 248, 0],
                            [sym("call-void"), "rt_acr_cblk_free", sym("pblk")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 32, 0],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 88, 0],
                [sym("set!"), sym("mons"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 96]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 96, 0],
                [sym("set!"), sym("imon"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 240]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 240, 0],
                [sym("set!"), sym("mhead"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 72]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 72, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 80, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 168, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200, 0],
                [sym("set!"), sym("amsg"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 112]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 112, 0],
                [sym("store"), sym("val"), [sym("i64->ptr"), sym("act")], 104, [None]],
                [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 40, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 48, 0],
                [
                    sym("if"),
                    [sym("!="), sym("atc"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("sc_act"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122944]], 0]
                            ],
                            [
                                sym("sc_lid"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122952]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("sc_act"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122944]], 0, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122952]], 0, 0],
                                [
                                    sym("let"),
                                    [[sym("old_wc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 104]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("=="), sym("sc_act"), sym("act")],
                                            [sym("=="), sym("old_wc"), sym("sc_act")],
                                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sc_act")], 88], 0]
                                        ],
                                        [sym("call-void"), "rt_acr_desc_release", sym("sc_act")],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 104, sym("sc_act")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 112, sym("sc_lid")],
                                            [sym("if"), [sym("!="), sym("old_wc"), 0], [sym("call-void"), "rt_acr_desc_release", sym("old_wc")]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("if"), [sym("!="), sym("atc"), 0], [sym("call-void"), "rt_acr_tc_ffi_release", sym("atc")]],
                [
                    sym("if"),
                    [sym("!="), sym("atc"), 0],
                    [
                        sym("let*"),
                        [
                            [
                                sym("slab_r"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0]
                            ],
                            [
                                sym("cns"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("slab_r"), 0],
                                    [sym("+"), sym("atc"), 123008],
                                    [sym("+"), [sym("+"), sym("sb"), sym("ssz")], 3456]
                                ]
                            ],
                            [
                                sym("bnsz"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("saved_ns"), 0], [sym("!="), sym("saved_ns"), sym("cns")]],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("munmap"), sym("saved_ns"), sym("bnsz")],
                                [sym("set!"), sym("saved_ns"), 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("saved_rb"), 0],
                                [sym("!="), sym("saved_rb"), [sym("+"), sym("cns"), sym("bnsz")]]
                            ],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("munmap"), sym("saved_rb"), 4096],
                                [sym("set!"), sym("saved_rb"), 0]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym(">"), sym("pcap"), 0],
                        [sym("!="), sym("sb"), 0],
                        [sym("!="), sym("atc"), 0],
                        [sym("=="), sym("ssz"), sym("cur_stk_sz")],
                        [sym(">"), sym("ssz"), 4096],
                        [
                            sym("=="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0],
                            0
                        ],
                        [sym("<"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 136], sym("pcap")]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_scrub_tc", sym("atc")],
                        [sym("call-void"), "rt_spin_lock", sym("w")],
                        [
                            sym("let"),
                            [[sym("pcnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 136]]],
                            [
                                sym("if"),
                                [sym("<"), sym("pcnt"), sym("pcap")],
                                [
                                    sym("let"),
                                    [[sym("phead"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 128]]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122944]], 0, sym("phead")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122952]], 0, sym("sb")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122960]], 0, sym("ssz")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122968]], 0, sym("saved_ns")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122976]], 0, sym("saved_rb")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 128, sym("atc")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 136, [sym("+"), sym("pcnt"), 1]],
                                    [sym("set!"), sym("pooled"), 1]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("w")]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0],
                            0
                        ],
                        [sym("!="), sym("atc"), 0]
                    ],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            sym("atc"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48]],
                                124104
                            ]
                        ],
                        [sym("call-void"), "rt_acr_tc_put", sym("atc")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("pooled"), 0],
                    [
                        sym("call-void"),
                        "rt_acr_free_actor_region",
                        sym("sb"),
                        sym("atc"),
                        sym("saved_ns"),
                        sym("saved_rb"),
                        sym("ssz")
                    ]
                ],
                [sym("call-void"), "rt_acr_tbl_unlink", sym("act")],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56, -1],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0, -1],
                [sym("if"), [sym("u>"), sym("amsg"), 15], [sym("call-void"), "rt_acr_sarg_free", sym("amsg")]],
                [
                    sym("let"),
                    [[sym("cur"), sym("i64"), sym("mhead")]],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                            [
                                sym("if"),
                                [
                                    sym("!="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], [sym("shl"), 1, 57]],
                                    0
                                ],
                                [sym("call-void"), "rt_acr_mv_drop", sym("cur")],
                                [sym("call-void"), "rt_w2p_msg_free", sym("cur")]
                            ],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 176], 0],
                    [sym("call-void"), "rt_acr_propagate_links", sym("act"), sym("is_err")]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("lid_r"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0], 4294967295]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_acr_rwatch_on_exit", sym("lid_r"), sym("is_err")]
                    ],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rmon_head"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_acr_rmon_purge_watcher", sym("lid_r")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), sym("imon"), 0], [sym("!="), sym("mons"), 0]],
                    [
                        sym("let*"),
                        [
                            [
                                sym("nid"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                            ],
                            [
                                sym("lid"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0], 4294967295]
                            ],
                            [sym("raw_pid"), sym("i64"), [sym("or"), [sym("shl"), sym("nid"), 32], sym("lid")]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("imon"), 0],
                            [
                                sym("call-void"),
                                "rt_acr_deliver_local_down",
                                sym("w"),
                                sym("imon"),
                                sym("raw_pid"),
                                sym("is_err")
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("mc"), sym("i64"), sym("mons")]],
                            [
                                sym("while"),
                                [sym("!="), sym("mc"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mc")], 0]],
                                        [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mc")], 8]]
                                    ],
                                    [sym("call-void"), "rt_w2p_mon_free", sym("mc")],
                                    [sym("call-void"), "rt_acr_deliver_local_down", sym("w"), sym("wid"), sym("raw_pid"), sym("is_err")],
                                    [sym("set!"), sym("mc"), sym("nxt")]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_acr_desc_release", sym("act")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_slot_oom",
            [[sym("w"), sym("i64")], [sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]]],
                [
                    sym("if"),
                    [sym("!="), sym("tc"), 0],
                    [
                        sym("let"),
                        [
                            [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40]],
                            [sym("oe"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48]]
                        ],
                        [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                        [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                        [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                        [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                            [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56, 0]
                    ]
                ],
                [sym("call-void"), "rt_acr_reap_actor", sym("w"), sym("act"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_worker_entry",
            [[sym("w"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("oa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("pdl_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("probing"), sym("i64"), 0],
                    [sym("ran"), sym("i64"), 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, sym("tc")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0, sym("w")],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 64, 1],
                [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 64], 129, 2147483647, 0, 0, 0],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [sym("act"), sym("i64"), 0],
                            [sym("min_dl"), sym("i64"), 0],
                            [sym("pushed_timer"), sym("i64"), 0],
                            [sym("wake_peer_t"), sym("i64"), 0],
                            [sym("sim"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184]]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("w")],
                        [
                            sym("let"),
                            [[sym("tk"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144], 1]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 144, sym("tk")],
                            [
                                sym("let"),
                                [
                                    [sym("th"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24]],
                                    [sym("now"), sym("i64"), 0]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 126472]], 0], 0],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("all_p"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("=="), [sym("and"), sym("tk"), 15], 0],
                                                        [
                                                            sym("and"),
                                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 80], 0],
                                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8], 0]
                                                        ]
                                                    ],
                                                    1,
                                                    0
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("or"),
                                                [sym("!="), sym("all_p"), 0],
                                                [
                                                    sym(">="),
                                                    [
                                                        sym("-"),
                                                        sym("tk"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 126480]], 0]
                                                    ],
                                                    2
                                                ]
                                            ],
                                            [
                                                sym("let-mv"),
                                                [[sym("rq"), sym("i64")], [sym("anow"), sym("i64")]],
                                                [sym("call"), "rt_acr_arm_pending_locked", sym("w"), sym("tc"), sym("tk"), sym("all_p")],
                                                [sym("if"), [sym("!="), sym("rq"), 0], [sym("set!"), sym("pushed_timer"), 1]],
                                                [sym("set!"), sym("now"), sym("anow")],
                                                [sym("set!"), sym("th"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 24]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("th"), 0],
                                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 0], 0],
                                        [
                                            sym("or"),
                                            [sym("=="), [sym("and"), sym("tk"), 15], 0],
                                            [
                                                sym("and"),
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 80], 0],
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8], 0]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("fired"), sym("i64"), 0]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("now"), 0],
                                            [sym("set!"), sym("now"), [sym("call"), "rt_acr_clock_now", sym("tc")]]
                                        ],
                                        [
                                            sym("while"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("th"), 0],
                                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 0], 0],
                                                [sym("<"), sym("fired"), 1024],
                                                [
                                                    sym("or"),
                                                    [sym("<"), sym("now"), 0],
                                                    [sym(">="), sym("now"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 16]]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 24]],
                                                    [sym("dl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 16]]
                                                ],
                                                [sym("call-void"), "rt_acr_theap_delete", sym("th"), 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 136, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 144, 0],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], 4],
                                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 128], sym("dl")]
                                                    ],
                                                    [
                                                        sym("let-mv"),
                                                        [[sym("_old_tm"), sym("i64")], [sym("tm_ok"), sym("b1")]],
                                                        [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16, 4, 0],
                                                        [
                                                            sym("if"),
                                                            sym("tm_ok"),
                                                            [
                                                                sym("progn"),
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 128, -1],
                                                                [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("cur")],
                                                                [sym("set!"), sym("pushed_timer"), 1]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_acr_desc_release", sym("cur")],
                                                [sym("set!"), sym("fired"), [sym("+"), sym("fired"), 1]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("th"), 0],
                                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 0], 0]
                                            ],
                                            [sym("set!"), sym("min_dl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("th")], 16]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("sim"), 0],
                                [
                                    sym("if"),
                                    [
                                        sym("!="),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0],
                                        0
                                    ],
                                    [sym("set!"), sym("act"), [sym("call"), "rt_acr_pop_ready", sym("w")]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("streak"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120]]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120, 0],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8], 0],
                                            [
                                                sym("or"),
                                                [sym("!="), sym("pushed_timer"), 0],
                                                [sym(">="), sym("streak"), 64],
                                                [sym("=="), [sym("and"), sym("tk"), 15], 0]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("rn"),
                                                    sym("i64"),
                                                    [
                                                        sym("if"),
                                                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80], 0],
                                                        [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 80, 0],
                                                        0
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("rn"), 0],
                                                [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rn")]
                                            ],
                                            [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8]],
                                            [
                                                sym("let"),
                                                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 56]]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 8, sym("nxt")],
                                                [sym("call-void"), "rt_acr_runq_dec_locked", sym("w"), 1],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("nxt"), 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 16, 0]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 1]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8], 0],
                                                [sym("set!"), sym("wake_peer_t"), 1]
                                            ]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("set!"),
                                                sym("act"),
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80], 0],
                                                    [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 80, 0],
                                                    0
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("act"), 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 1],
                                                [
                                                    sym("progn"),
                                                    [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8]],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("act"), 0],
                                                        [
                                                            sym("let"),
                                                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 56]]],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 8, sym("nxt")],
                                                            [sym("call-void"), "rt_acr_runq_dec_locked", sym("w"), 1],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("nxt"), 0],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 16, 0]
                                                            ],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 1]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("pushed_timer"), 0],
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8], 0]
                                ],
                                [sym("set!"), sym("wake_peer_t"), 1]
                            ],
                            [sym("call-void"), "rt_spin_unlock", sym("w")],
                            [
                                sym("if"),
                                [sym("!="), sym("wake_peer_t"), 0],
                                [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("act"), 0],
                                    [sym("=="), sym("sim"), 0],
                                    [sym("=="), [sym("and"), sym("tk"), 7], 0],
                                    [
                                        sym("!="),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_wshards"]], 0],
                                        0
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0],
                                        [sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 0, 0, 0, 0]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), sym("tk"), 63], 0],
                                        [sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 0, 0, 0]
                                    ]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pdl_i")], 0, 0],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("act"), 0], [sym("=="), sym("sim"), 0]],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("!="), [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0, 0],
                                        [sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 0, 0, 1, sym("oa_i")],
                                        [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("act"), 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0, 0],
                                        [sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 1, sym("oa_i"), sym("pdl_i")],
                                        [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("act"), 0],
                            [sym("set!"), sym("act"), [sym("call"), "rt_acr_try_steal", sym("w")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("act"), 0],
                                [sym("!="), sym("ran"), 0],
                                [sym("=="), sym("sim"), 0],
                                [sym("=="), [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0],
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pdl_i")], 0], 0]
                            ],
                            [
                                sym("let"),
                                [[sym("sp"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("sp"), 4096],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80], 0],
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 8], 0]
                                        ],
                                        [sym("break")]
                                    ],
                                    [sym("spin-hint")],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), sym("sp"), 255], 255],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("act"), [sym("call"), "rt_acr_try_steal", sym("w")]],
                                            [sym("if"), [sym("!="), sym("act"), 0], [sym("break")]]
                                        ]
                                    ],
                                    [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), sym("act"), 0],
                                        [
                                            sym("or"),
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80], 0],
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 8], 0]
                                        ]
                                    ],
                                    [sym("continue")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("act"), 0],
                            [
                                sym("let*"),
                                [
                                    [sym("wseq_s"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 32]],
                                    [
                                        sym("has_wsh"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("sim"), 0],
                                            [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")],
                                            0
                                        ]
                                    ],
                                    [sym("smode"), sym("i64"), [sym("if"), [sym("!="), sym("has_wsh"), 0], 2, 1]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("tdp"),
                                            sym("ptr"),
                                            [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48], 124112]]
                                        ],
                                        [sym("td"), sym("i64"), [sym("load"), sym("i64"), sym("tdp"), 0]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("td"), 0],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), sym("tdp"), 0, 0],
                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0, sym("td")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("_sf_old"), sym("i64")], [sym("_sf_ok"), sym("b1")]],
                                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("w")], 176, 0, sym("smode")],
                                    [sym("call-void"), "rt_spin_lock", sym("w")],
                                    [
                                        sym("let"),
                                        [
                                            [sym("local_head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8]],
                                            [sym("local_next"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 80]]
                                        ],
                                        [sym("call-void"), "rt_spin_unlock", sym("w")],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("or"), [sym("!="), sym("local_head"), 0], [sym("!="), sym("local_next"), 0]],
                                                [
                                                    sym("or"),
                                                    [sym("=="), sym("sim"), 0],
                                                    [
                                                        sym("!="),
                                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0],
                                                        0
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 176, 0],
                                                [sym("continue")]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("=="), sym("smode"), 1],
                                            [sym("=="), sym("sim"), 0],
                                            [sym("!="), [sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 176, 0],
                                            [sym("continue")]
                                        ]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("lg_p"),
                                                sym("i64"),
                                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48], 124080]
                                            ],
                                            [sym("lg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lg_p")], 0]],
                                            [
                                                sym("mw"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [
                                                            sym("!="),
                                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]], 0],
                                                            0
                                                        ],
                                                        [
                                                            sym(">"),
                                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0],
                                                            1
                                                        ]
                                                    ],
                                                    1,
                                                    0
                                                ]
                                            ],
                                            [
                                                sym("cand"),
                                                sym("i64"),
                                                [sym("if"), [sym("and"), [sym("!="), sym("mw"), 0], [sym("=="), sym("lg"), 0]], 1, 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("cand"), 0],
                                            [
                                                sym("progn"),
                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0, 1],
                                                [sym("fence")]
                                            ]
                                        ],
                                        [sym("set!"), sym("act"), [sym("call"), "rt_acr_try_steal", sym("w")]],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("=="), sym("act"), 0], [sym("=="), sym("sim"), 0]],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0, 0],
                                                [sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 1, sym("oa_i"), sym("pdl_i")],
                                                [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("act"), 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("cand"), 0],
                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0, -1]
                                                ],
                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 176, 0]
                                            ],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("seen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 168]],
                                                    [sym("pdl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pdl_i")], 0]],
                                                    [
                                                        sym("short"),
                                                        sym("i64"),
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("or"),
                                                                [sym("!="), [sym("and"), sym("seen"), 1], 0],
                                                                [sym("and"), [sym("!="), sym("mw"), 0], [sym("=="), sym("cand"), 0]]
                                                            ],
                                                            1,
                                                            0
                                                        ]
                                                    ],
                                                    [
                                                        sym("watch"),
                                                        sym("i64"),
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [sym("=="), sym("short"), 0],
                                                                [sym("!="), [sym("and"), sym("seen"), 2], 0],
                                                                [sym("!="), sym("cand"), 0],
                                                                [
                                                                    sym("=="),
                                                                    [
                                                                        sym("-"),
                                                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0],
                                                                        sym("probing")
                                                                    ],
                                                                    0
                                                                ]
                                                            ],
                                                            1,
                                                            0
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym(">"), sym("pdl"), 0],
                                                        [sym("or"), [sym("=="), sym("min_dl"), 0], [sym("<"), sym("pdl"), sym("min_dl")]]
                                                    ],
                                                    [sym("set!"), sym("min_dl"), sym("pdl")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("=="), sym("short"), 0],
                                                        [sym("=="), sym("watch"), 0],
                                                        [sym("!="), sym("cand"), 0]
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("probing"), 0],
                                                            [
                                                                sym("progn"),
                                                                [sym("set!"), sym("probing"), 0],
                                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0, -1]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), [sym("call"), "rt_acr_peer_runnext_locked", sym("w")], 0],
                                                            [sym("set!"), sym("watch"), 1]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("or"), [sym("!="), sym("short"), 0], [sym("!="), sym("watch"), 0]],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("bd"),
                                                                sym("i64"),
                                                                [
                                                                    sym("+"),
                                                                    [sym("call"), "rt_acr_clock_now", sym("tc")],
                                                                    [sym("if"), [sym("!="), sym("short"), 0], 250000, 2000000]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("probing"), 0],
                                                            [
                                                                sym("progn"),
                                                                [sym("set!"), sym("probing"), 1],
                                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0, 1]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("cand"), 0],
                                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0, -1]
                                                        ],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), sym("lg_p")],
                                                            0,
                                                            [
                                                                sym("if"),
                                                                [sym("!="), [sym("and"), sym("seen"), 1], 0],
                                                                4,
                                                                [sym("if"), [sym(">"), sym("lg"), 0], [sym("-"), sym("lg"), 1], 0]
                                                            ]
                                                        ],
                                                        [sym("set!"), sym("cand"), 0],
                                                        [
                                                            sym("if"),
                                                            [sym("or"), [sym("=="), sym("min_dl"), 0], [sym("<"), sym("bd"), sym("min_dl")]],
                                                            [sym("set!"), sym("min_dl"), sym("bd")]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("=="), sym("sim"), 0],
                                                        [sym("=="), [sym("and"), sym("seen"), 1], 0],
                                                        [sym("=="), sym("lg"), 0]
                                                    ],
                                                    [sym("call-void"), "rt_acr_slab_reclaim_idle", sym("w"), sym("wseq_s"), sym("min_dl")]
                                                ],
                                                [sym("set!"), sym("ran"), 0],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("smode"), 2],
                                                    [
                                                        sym("progn"),
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0, 0],
                                                        [sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 1, sym("min_dl"), 1, sym("oa_i")],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("cand"), 0],
                                                            [
                                                                sym("progn"),
                                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0, -1],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("lg_p")], 0, 4]
                                                            ]
                                                        ],
                                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 176, 0],
                                                        [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa_i")], 0]],
                                                        [sym("if"), [sym("=="), sym("act"), 0], [sym("continue")]]
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("if"),
                                                            [sym(">"), sym("min_dl"), 0],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("sec"), sym("i64"), [sym("udiv"), sym("min_dl"), 1000000000]],
                                                                    [sym("nsec"), sym("i64"), [sym("-"), sym("min_dl"), [sym("*"), sym("sec"), 1000000000]]],
                                                                    [sym("tsp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]
                                                                ],
                                                                [sym("store"), sym("i64"), sym("tsp"), 0, sym("sec")],
                                                                [sym("store"), sym("i64"), sym("tsp"), 8, sym("nsec")],
                                                                [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 32], 137, sym("wseq_s"), sym("ts_i"), 0, -1]
                                                            ],
                                                            [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 32], 128, sym("wseq_s"), 0, 0, 0]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("cand"), 0],
                                                            [
                                                                sym("progn"),
                                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0, -1],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("lg_p")], 0, 4]
                                                            ]
                                                        ],
                                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 176, 0],
                                                        [sym("continue")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("ran"), 1],
                        [
                            sym("if"),
                            [sym("!="), sym("probing"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("probing"), 0],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [
                                            sym("=="),
                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_nappers"]], 0, -1],
                                            1
                                        ],
                                        [
                                            sym("!="),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_idle_sleepers"]], 0],
                                            0
                                        ],
                                        [sym("!="), [sym("call"), "rt_acr_peer_runnext_locked", sym("w")], 0]
                                    ],
                                    [sym("call-void"), "rt_acr_signal_sleeping_peer", sym("w")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32], 0],
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248], 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_acr_stk_attach", sym("act")], 0],
                                [sym("progn"), [sym("call-void"), "rt_acr_reap_actor", sym("w"), sym("act"), 1], [sym("continue")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32], 0],
                            [
                                sym("let*"),
                                [
                                    [sym("started"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24]],
                                    [
                                        sym("ntc"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("started"), 0],
                                            [sym("call"), "rt_acr_tc_fresh"],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_tc_oom"]], 0], 0],
                                                [sym("call"), "rt_acr_tc_alloc"],
                                                0
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("ntc"), 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("set!"),
                                            sym("ntc"),
                                            [
                                                sym("load"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48]],
                                                124104
                                            ]
                                        ],
                                        [sym("call-void"), "rt_acr_clear_tc", sym("ntc")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ntc")], 0, sym("ntc")],
                                        [sym("store"), sym("val"), [sym("i64->ptr"), sym("ntc")], 65480, [None]],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 192, 2]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("started"), 0],
                                    [
                                        sym("call-void"),
                                        "rt_acr_tc_snapshot",
                                        sym("ntc"),
                                        [
                                            sym("+"),
                                            [
                                                sym("+"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48]
                                            ],
                                            2560
                                        ],
                                        1
                                    ]
                                ],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 32, sym("ntc")]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24], 0],
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40], 0]
                            ],
                            [
                                sym("let-mv"),
                                [
                                    [sym("fstk"), sym("i64")],
                                    [sym("_ftc"), sym("i64")],
                                    [sym("_fns"), sym("i64")],
                                    [sym("_frb"), sym("i64")]
                                ],
                                [sym("call"), "rt_acr_alloc_actor_region"],
                                [
                                    sym("if"),
                                    [sym("=="), sym("fstk"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_acr_slot_oom", sym("w"), sym("act")], [sym("continue")]]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 40, sym("fstk")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24], 0],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("lns"),
                                        sym("i64"),
                                        [
                                            sym("+"),
                                            [
                                                sym("+"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48]
                                            ],
                                            3456
                                        ]
                                    ],
                                    [
                                        sym("srsp"),
                                        sym("i64"),
                                        [
                                            sym("call"),
                                            "rt_acr_init_tc",
                                            sym("act"),
                                            sym("w"),
                                            sym("lns"),
                                            [
                                                sym("+"),
                                                sym("lns"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 24, sym("srsp")]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("atc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]],
                                [
                                    sym("budget"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slice_budget"]], 0]
                                ],
                                [
                                    sym("slice"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 184], 0],
                                        sym("budget"),
                                        [sym("+"), 1, [sym("urem"), [sym("call"), "rt_acr_sim_rand"], sym("budget")]]
                                    ]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122880]], 0, sym("slice")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122896]], 0, sym("w")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122912]], 0, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122928]], 0, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88, sym("act")],
                            [
                                sym("call-void"),
                                "rt_acr_ctx_switch",
                                [sym("+"), sym("w"), 40],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24],
                                sym("atc")
                            ],
                            [
                                sym("let"),
                                [[sym("hprev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 96]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("hprev"), 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96, 0],
                                        [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("hprev"), 64]]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("act"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 88]],
                            [sym("set!"), sym("atc"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("yk"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122928]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("yk"), 1],
                                    [
                                        sym("let"),
                                        [[sym("wake_p"), sym("i64"), 0]],
                                        [sym("call-void"), "rt_spin_lock", sym("w")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0],
                                        [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                        [
                                            sym("if"),
                                            [
                                                sym("!="),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]
                                            ],
                                            [sym("set!"), sym("wake_p"), 1]
                                        ],
                                        [sym("call-void"), "rt_spin_unlock", sym("w")],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("wake_p"), 0],
                                            [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("yk"), 2], [sym("=="), sym("yk"), 6]],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("park_dl"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122936]], 0]
                                                ],
                                                [sym("stk_c"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40]],
                                                [sym("ssz_c"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48]],
                                                [
                                                    sym("detach"),
                                                    sym("i64"),
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("=="), sym("yk"), 6],
                                                            [
                                                                sym("!="),
                                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0],
                                                                0
                                                            ],
                                                            [sym("!="), sym("stk_c"), 0]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [
                                                                    sym(">"),
                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0],
                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0]
                                                                ],
                                                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 168], 0],
                                                                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2],
                                                                [sym("!="), [sym("call"), "rt_acr_tc_clean", sym("atc")], 0]
                                                            ],
                                                            1,
                                                            0
                                                        ],
                                                        0
                                                    ]
                                                ],
                                                [
                                                    sym("b"),
                                                    sym("i64"),
                                                    [
                                                        sym("+"),
                                                        [sym("+"), sym("stk_c"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48]],
                                                        2560
                                                    ]
                                                ],
                                                [sym("blk_c"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248]],
                                                [sym("sdet"), sym("i64"), 0]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("detach"), 0],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("sc_act"),
                                                            sym("i64"),
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122944]], 0]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("sc_act"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122944]], 0, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("atc"), 122952]], 0, 0],
                                                            [sym("call-void"), "rt_acr_desc_release", sym("sc_act")]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("!="), sym("detach"), 0], [sym("!="), sym("blk_c"), 0]],
                                                [sym("set!"), sym("sdet"), [sym("call"), "rt_acr_stk_detach", sym("act"), sym("atc"), sym("blk_c")]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("!="), sym("detach"), 0], [sym("=="), sym("sdet"), 0]],
                                                [sym("call-void"), "rt_acr_tc_snapshot", sym("atc"), sym("b"), 0]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]], [sym("wake_p"), sym("i64"), 0]],
                                                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("detach"), 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 32, 0]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("sdet"), 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 40, 0]
                                                ],
                                                [sym("call-void"), "rt_spin_lock", sym("w")],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168], 0],
                                                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2]
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                                                        [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("!="),
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8],
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]
                                                            ],
                                                            [sym("set!"), sym("wake_p"), 1]
                                                        ]
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), sym("act")],
                                                            120,
                                                            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 120], 1]
                                                        ],
                                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 4],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), [sym("call"), "rt_acr_park_timer_locked", sym("w"), sym("act"), sym("park_dl")], 0],
                                                            [
                                                                sym("progn"),
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                                                                [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_spin_unlock", sym("w")],
                                                [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                                [sym("if"), [sym("!="), sym("detach"), 0], [sym("call-void"), "rt_acr_tc_put", sym("atc")]],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("sdet"), 0],
                                                    [
                                                        sym("let"),
                                                        [[sym("cn"), sym("i64"), [sym("+"), sym("b"), 896]]],
                                                        [
                                                            sym("call-void"),
                                                            "rt_acr_free_actor_region",
                                                            sym("stk_c"),
                                                            0,
                                                            sym("cn"),
                                                            [
                                                                sym("+"),
                                                                sym("cn"),
                                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                                                            ],
                                                            sym("ssz_c")
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("wake_p"), 0],
                                                    [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("=="), sym("yk"), 3], [sym("=="), sym("yk"), 4]],
                                            [
                                                sym("call-void"),
                                                "rt_acr_reap_actor",
                                                sym("w"),
                                                sym("act"),
                                                [sym("if"), [sym("=="), sym("yk"), 3], 0, 1]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("yk"), 5],
                                                [
                                                    sym("let"),
                                                    [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]], [sym("wake_p"), sym("i64"), 0]],
                                                    [sym("call-void"), "rt_spin_lock", sym("mlk")],
                                                    [sym("call-void"), "rt_spin_lock", sym("w")],
                                                    [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 216], 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                                                            [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("!="),
                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8],
                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]
                                                                ],
                                                                [sym("set!"), sym("wake_p"), 1]
                                                            ]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 5],
                                                            [
                                                                sym("store"),
                                                                sym("i64"),
                                                                [sym("i64->ptr"), sym("act")],
                                                                120,
                                                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 120], 1]
                                                            ],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_spin_unlock", sym("w")],
                                                    [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("wake_p"), 0],
                                                        [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                                                    ]
                                                ],
                                                [sym("sys-void"), sym("exit_group"), 125]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_sim_release",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [
                        sym("sw"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("sw"), 0], [sym("ret")]],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0],
                        0
                    ],
                    [
                        sym("progn"),
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0, 1],
                        [sym("fence")]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("wk"), sym("i64"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("sw")]]],
                    [
                        sym("if"),
                        [sym("!="), sym("wk"), 0],
                        [sym("call-void"), "rt_acr_signal_worker", sym("sw"), sym("wk")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_park_wait_io",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("while"),
                [sym("=="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("act")], 216, 0], 0],
                [
                    sym("if"),
                    [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 8], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_sim_release"],
                        [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 216], 128, 0, 0, 0, 0]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                            [
                                sym("w"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0]
                            ],
                            [sym("sched_rsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 40]],
                            [sym("sched_tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928]], 0, 5],
                        [
                            sym("call-void"),
                            "rt_acr_ctx_switch",
                            [sym("+"), sym("act"), 24],
                            sym("sched_rsp"),
                            sym("sched_tc")
                        ],
                        [sym("call-void"), "rt_acr_finish_handoff"]
                    ]
                ]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym(">="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 8], 0],
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122880]],
                    0,
                    0
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_wake_from_io",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]]],
                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216, 1],
                [
                    sym("let"),
                    [[sym("widx"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8]]],
                    [
                        sym("if"),
                        [sym("<"), sym("widx"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                            [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 216], 129, 1, 0, 0, 0],
                            [sym("ret")]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("warr"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                                ],
                                [sym("w"), sym("i64"), 0],
                                [sym("need_wake"), sym("i64"), 0],
                                [sym("wake_peer"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [sym("set!"), sym("w"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192]]],
                                [sym("call-void"), "rt_spin_lock", sym("w")],
                                [
                                    sym("let"),
                                    [[sym("widx2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 8]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("widx2"), sym("widx")],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 16], 5],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                                                    [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                    [sym("set!"), sym("wake_peer"), 1],
                                                    [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("!="), sym("need_wake"), 0],
                                                            [
                                                                sym("=="),
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8],
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]
                                                            ]
                                                        ],
                                                        [sym("set!"), sym("wake_peer"), 0]
                                                    ]
                                                ]
                                            ],
                                            [sym("call-void"), "rt_spin_unlock", sym("w")],
                                            [sym("break")]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_spin_unlock", sym("w")],
                                            [sym("set!"), sym("widx"), sym("widx2")],
                                            [sym("if"), [sym("<"), sym("widx"), 0], [sym("break")]]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                            [
                                sym("if"),
                                [sym("!="), sym("need_wake"), 0],
                                [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("wake_peer"), 0],
                                [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_probe_fsgsbase",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("!="), [sym("arch-id")], 0], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [
                        sym("afd"),
                        sym("i64"),
                        [sym("sys"), sym("openat"), -100, [sym("val->i64"), [sym("data"), "acr_d_auxv_path"]], 524288, 0]
                    ]
                ],
                [sym("if"), [sym("<"), sym("afd"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("abuf"), sym("ptr"), [sym("alloca"), 1024]],
                        [sym("rem"), sym("i64"), 0],
                        [sym("use_fsgs"), sym("i64"), 0],
                        [sym("done_aux"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("=="), sym("done_aux"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nr"),
                                    sym("i64"),
                                    [
                                        sym("sys"),
                                        sym("read"),
                                        sym("afd"),
                                        [sym("+"), [sym("ptr->i64"), sym("abuf")], sym("rem")],
                                        [sym("-"), 1024, sym("rem")]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("nr"), -4], [sym("continue")]],
                            [sym("if"), [sym("<="), sym("nr"), 0], [sym("break")]],
                            [
                                sym("let"),
                                [[sym("tot"), sym("i64"), [sym("+"), sym("rem"), sym("nr")]], [sym("off"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("off"), 16], sym("tot")],
                                    [
                                        sym("let"),
                                        [
                                            [sym("at"), sym("i64"), [sym("load"), sym("i64"), sym("abuf"), sym("off")]],
                                            [sym("av"), sym("i64"), [sym("load"), sym("i64"), sym("abuf"), [sym("+"), sym("off"), 8]]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("at"), 0],
                                            [sym("progn"), [sym("set!"), sym("done_aux"), 1], [sym("break")]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("=="), sym("at"), 26], [sym("!="), [sym("and"), sym("av"), 2], 0]],
                                            [sym("progn"), [sym("set!"), sym("use_fsgs"), 1], [sym("set!"), sym("done_aux"), 1], [sym("break")]]
                                        ]
                                    ],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 16]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("done_aux"), 0],
                                    [
                                        sym("let"),
                                        [[sym("new_rem"), sym("i64"), [sym("-"), sym("tot"), sym("off")]]],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("off"), 0],
                                            [
                                                sym("let"),
                                                [[sym("j"), sym("i64"), 0]],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("j"), sym("new_rem")],
                                                    [
                                                        sym("store"),
                                                        sym("i8"),
                                                        sym("abuf"),
                                                        sym("j"),
                                                        [sym("load"), sym("i8"), sym("abuf"), [sym("+"), sym("off"), sym("j")]]
                                                    ],
                                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("rem"), sym("new_rem")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("sys-void"), sym("close"), sym("afd")],
                    [sym("ret"), sym("use_fsgs")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_probe_pagesz",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("apple"), [sym("ret"), 16384]],
                [
                    sym("portable"),
                    [sym("if"), [sym("=="), [sym("arch-id")], 0], [sym("ret"), 4096]],
                    [
                        sym("let"),
                        [
                            [
                                sym("afd"),
                                sym("i64"),
                                [sym("sys"), sym("openat"), -100, [sym("val->i64"), [sym("data"), "acr_d_auxv_path"]], 524288, 0]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("afd"), 0], [sym("ret"), 65536]],
                        [
                            sym("let"),
                            [
                                [sym("abuf"), sym("ptr"), [sym("alloca"), 1024]],
                                [sym("tot"), sym("i64"), 0],
                                [sym("pg"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("tot"), 1024],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("nr"),
                                            sym("i64"),
                                            [
                                                sym("sys"),
                                                sym("read"),
                                                sym("afd"),
                                                [sym("+"), [sym("ptr->i64"), sym("abuf")], sym("tot")],
                                                [sym("-"), 1024, sym("tot")]
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("nr"), -4], [sym("continue")]],
                                    [sym("if"), [sym("<="), sym("nr"), 0], [sym("break")]],
                                    [sym("set!"), sym("tot"), [sym("+"), sym("tot"), sym("nr")]]
                                ]
                            ],
                            [sym("sys-void"), sym("close"), sym("afd")],
                            [
                                sym("let"),
                                [[sym("off"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("off"), 16], sym("tot")],
                                    [
                                        sym("let"),
                                        [[sym("at"), sym("i64"), [sym("load"), sym("i64"), sym("abuf"), sym("off")]]],
                                        [sym("if"), [sym("=="), sym("at"), 0], [sym("break")]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("at"), 6],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("pg"), [sym("load"), sym("i64"), sym("abuf"), [sym("+"), sym("off"), 8]]],
                                                [sym("break")]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 16]]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("pg"), 0], [sym("ret"), 65536]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("pg"), 4096],
                                    [sym("=="), sym("pg"), 16384],
                                    [sym("=="), sym("pg"), 65536]
                                ],
                                [sym("ret"), sym("pg")]
                            ],
                            [sym("ret"), 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_ensure_sched",
            None,
            sym("->"),
            None,
            [
                sym("if"),
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_inited"]], 0], 0],
                [sym("ret")]
            ],
            [sym("call-void"), "rt_w2p_enter_multicore"],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_ok"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_err"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_down"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_normal"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_error"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_noproc"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_exit"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_kill"]],
            [sym("call"), "rt_acr_tbl_ensure"],
            [sym("call"), "rt_acr_ensure_main"],
            [
                sym("let"),
                [[sym("slk"), sym("i64"), [sym("sym-addr"), "acr_sched_lock"]]],
                [sym("call-void"), "rt_spin_lock", sym("slk")],
                [
                    sym("if"),
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_inited"]], 0], 0],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("slk")], [sym("ret")]]
                ],
                [
                    sym("let"),
                    [[sym("tfd"), sym("i64"), [sym("sys"), sym("fcntl"), 0, 1030, 512]]],
                    [sym("if"), [sym(">="), sym("tfd"), 0], [sym("sys-void"), sym("close"), sym("tfd")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ncpu"), sym("i64"), [sym("call"), "rt_w2p_count_online_cpus"]],
                        [
                            sym("def_w"),
                            sym("i64"),
                            [sym("if"), [sym("<="), sym("ncpu"), 0], 1, [sym("if"), [sym(">"), sym("ncpu"), 4], 4, sym("ncpu")]]
                        ],
                        [sym("sim_seed"), sym("i64"), [sym("call"), "rt_acr_parse_sim_seed"]],
                        [
                            sym("nw_env"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_workers"]],
                                18,
                                sym("def_w"),
                                1,
                                64
                            ]
                        ],
                        [sym("nw"), sym("i64"), [sym("if"), [sym("!="), sym("sim_seed"), 0], 1, sym("nw_env")]],
                        [
                            sym("budget"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_budget"]],
                                17,
                                2000,
                                1,
                                100000000
                            ]
                        ],
                        [
                            sym("stk_kb"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_stack_kb"]],
                                19,
                                256,
                                64,
                                2048
                            ]
                        ],
                        [
                            sym("mframe"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_max_frame"]], 0]
                        ],
                        [
                            sym("guard_bytes"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), [sym("arch-id")], 1],
                                [sym("+"), 278528, [sym("and"), [sym("+"), sym("mframe"), 16383], -16384]],
                                [sym("+"), 266240, [sym("and"), [sym("+"), sym("mframe"), 4095], -4096]]
                            ]
                        ],
                        [
                            sym("stk_bytes"),
                            sym("i64"),
                            [
                                sym("+"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("arch-id")], 1],
                                    [sym("and"), [sym("+"), [sym("*"), sym("stk_kb"), 1024], 16383], -16384],
                                    [sym("and"), [sym("+"), [sym("*"), sym("stk_kb"), 1024], 4095], -4096]
                                ],
                                sym("guard_bytes")
                            ]
                        ],
                        [
                            sym("max_live"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_max_live"]],
                                19,
                                100000,
                                1,
                                1000000
                            ]
                        ],
                        [
                            sym("max_mbox"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_max_mbox"]],
                                19,
                                1000000,
                                1,
                                100000000
                            ]
                        ],
                        [
                            sym("pool_cap"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_pool_cap"]],
                                19,
                                256,
                                0,
                                256
                            ]
                        ],
                        [
                            sym("steal_env"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_work_steal"]],
                                21,
                                1,
                                0,
                                1
                            ]
                        ],
                        [sym("steal_en"), sym("i64"), [sym("if"), [sym("!="), sym("sim_seed"), 0], 0, sym("steal_env")]],
                        [
                            sym("guard_pg"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_guard_pages"]],
                                22,
                                0,
                                0,
                                1
                            ]
                        ],
                        [
                            sym("slab_en"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("!="), sym("guard_pg"), 0],
                                0,
                                [
                                    sym("call"),
                                    "rt_acr_parse_env_u64",
                                    [sym("val->i64"), [sym("data"), "acr_d_env_slab"]],
                                    15,
                                    1,
                                    0,
                                    1
                                ]
                            ]
                        ],
                        [
                            sym("nur_kb"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_nursery_kb"]],
                                21,
                                16,
                                16,
                                256
                            ]
                        ],
                        [
                            sym("nur_bytes"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), [sym("arch-id")], 1],
                                [sym("and"), [sym("+"), [sym("*"), sym("nur_kb"), 1024], 16383], -16384],
                                [sym("and"), [sym("+"), [sym("*"), sym("nur_kb"), 1024], 4095], -4096]
                            ]
                        ],
                        [
                            sym("tc_cache"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_tc_cache"]],
                                19,
                                1024,
                                0,
                                1000000
                            ]
                        ],
                        [
                            sym("fsgs_env"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_fsgsbase"]],
                                19,
                                1,
                                0,
                                1
                            ]
                        ],
                        [
                            sym("use_fsgs"),
                            sym("i64"),
                            [sym("if"), [sym("!="), sym("fsgs_env"), 0], [sym("call"), "rt_acr_probe_fsgsbase"], 0]
                        ],
                        [sym("tc_pgsz"), sym("i64"), [sym("call"), "rt_acr_probe_pagesz"]]
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_use_fsgsbase"]],
                        0,
                        sym("use_fsgs")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_pgsz"]],
                        0,
                        sym("tc_pgsz")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]],
                        0,
                        sym("sim_seed")
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_rng"]], 0, sym("sim_seed")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("sim_seed"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("fail_reattach"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_acr_parse_env_u64",
                                        [sym("val->i64"), [sym("data"), "acr_d_env_sim_tc_oom"]],
                                        21,
                                        0,
                                        0,
                                        1
                                    ]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_tc_oom"]],
                                0,
                                sym("fail_reattach")
                            ]
                        ]
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]],
                        0,
                        sym("slab_en")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]],
                        0,
                        sym("nur_bytes")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]],
                        0,
                        sym("tc_cache")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]],
                        0,
                        sym("pool_cap")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_steal_enabled"]],
                        0,
                        sym("steal_en")
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0, sym("nw")],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_slice_budget"]],
                        0,
                        sym("budget")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]],
                        0,
                        sym("stk_bytes")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_guard_bytes"]],
                        0,
                        sym("guard_bytes")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_max_live"]],
                        0,
                        sym("max_live")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_max_mbox"]],
                        0,
                        sym("max_mbox")
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("wbytes"), sym("i64"), [sym("and"), [sym("+"), [sym("*"), sym("nw"), 192], 4095], -4096]],
                            [sym("warr"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("wbytes"), 3, 34, -1, 0]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("warr"), 0], [sym("u>"), sym("warr"), -4096]],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("store-rel"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]],
                            0,
                            sym("warr")
                        ],
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nw")],
                                [
                                    sym("impl"),
                                    [
                                        sym("apple"),
                                        [
                                            sym("let"),
                                            [
                                                [sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("i"), 192]]],
                                                [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("tc"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                                    [sym("ret")]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("slab_en"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("etc"), sym("i64"), [sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]]],
                                                    [
                                                        sym("if"),
                                                        [sym("or"), [sym("<="), sym("etc"), 0], [sym("u>"), sym("etc"), -4096]],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                                            [sym("ret")]
                                                        ]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 124104, sym("etc")]
                                                ]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72, sym("i")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 184, sym("sim_seed")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, sym("tc")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122880]], 0, 1125899906842624],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0, sym("w")],
                                            [
                                                sym("if"),
                                                [
                                                    sym("<"),
                                                    [
                                                        sym("call"),
                                                        "rt_pal_thread_spawn_tc",
                                                        [sym("sym-addr"), "rt_acr_worker_entry"],
                                                        sym("w"),
                                                        sym("tc"),
                                                        sym("tid_out")
                                                    ],
                                                    0
                                                ],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("slab_en"), 0],
                                                        [
                                                            sym("sys-void"),
                                                            sym("munmap"),
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 124104],
                                                            131072
                                                        ]
                                                    ],
                                                    [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                    [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                                    [sym("ret")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("android"),
                                        [
                                            sym("let"),
                                            [
                                                [sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("i"), 192]]],
                                                [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("tc"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                                    [sym("ret")]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("slab_en"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("etc"), sym("i64"), [sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]]],
                                                    [
                                                        sym("if"),
                                                        [sym("or"), [sym("<="), sym("etc"), 0], [sym("u>"), sym("etc"), -4096]],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                                            [sym("ret")]
                                                        ]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 124104, sym("etc")]
                                                ]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72, sym("i")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 184, sym("sim_seed")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, sym("tc")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122880]], 0, 1125899906842624],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0, sym("w")],
                                            [
                                                sym("if"),
                                                [
                                                    sym("<"),
                                                    [
                                                        sym("call"),
                                                        "rt_pal_thread_spawn_tc",
                                                        [sym("sym-addr"), "rt_acr_worker_entry"],
                                                        sym("w"),
                                                        sym("tc"),
                                                        sym("tid_out")
                                                    ],
                                                    0
                                                ],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("slab_en"), 0],
                                                        [
                                                            sym("sys-void"),
                                                            sym("munmap"),
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 124104],
                                                            131072
                                                        ]
                                                    ],
                                                    [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                    [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                                    [sym("ret")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("portable"),
                                        [
                                            sym("let*"),
                                            [
                                                [sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("i"), 192]]],
                                                [sym("map_sz"), sym("i64"), [sym("if"), [sym("=="), sym("slab_en"), 0], 2097152, 2228224]],
                                                [sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("map_sz"), 3, 34, -1, 0]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                                    [sym("ret")]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                                                    [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                                    [sym("ret")]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("tc"),
                                                        sym("i64"),
                                                        [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, [sym("+"), sym("stk"), 131072], 0, 0, 0]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("tc"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                                                        [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                                        [sym("ret")]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("slab_en"), 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 124104, [sym("+"), sym("stk"), 2097152]]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 72, sym("i")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 184, sym("sim_seed")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 48, sym("tc")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122880]], 0, 1125899906842624],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0, sym("w")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("tid"),
                                                            sym("i64"),
                                                            [
                                                                sym("call"),
                                                                "rt_clone_thread",
                                                                [sym("sym-addr"), "rt_acr_worker_entry"],
                                                                sym("w"),
                                                                [sym("+"), sym("stk"), 2097136],
                                                                sym("tc")
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), sym("tid"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            [sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                                                            [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_sched_err"]],
                                                            [sym("ret")]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("j"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("j"), sym("nw")],
                                [
                                    sym("let"),
                                    [[sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("j"), 192]]]],
                                    [
                                        sym("while"),
                                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 64], 0],
                                        [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 64], 128, 0, 0, 0, 0]
                                    ]
                                ],
                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                            ]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_inited"]], 0, 1],
                        [sym("call-void"), "rt_spin_unlock", sym("slk")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_reclaim_heap_keep_rb",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w2p_pool_reset_scratch"],
            [sym("tc-store"), sym("is-major"), 0],
            [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]], 0], 0],
                [
                    sym("let"),
                    [
                        [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                        [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                        [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                        [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]],
                        [sym("rb"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                        [sym("rc"), sym("i64"), [sym("tc-load"), sym("remset-cap")]],
                        [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                        [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
                    ],
                    [sym("tc-store"), sym("old-start"), 0],
                    [sym("tc-store"), sym("old-end"), 0],
                    [sym("tc-store"), sym("old-bump"), 0],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("alt_s"), 0],
                            [sym("!="), sym("alt_s"), sym("os")],
                            [sym("!="), sym("alt_s"), sym("ns")],
                            [sym("u>"), sym("alt_e"), sym("alt_s")]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]]
                    ],
                    [sym("tc-store"), sym("old-alt-start"), 0],
                    [sym("tc-store"), sym("old-alt-end"), 0],
                    [sym("tc-store"), sym("remset-count"), 0],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("rb"), 0], [sym("!="), sym("rc"), 512]],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym(">"), sym("rc"), 0],
                                [sym("sys-void"), sym("munmap"), sym("rb"), [sym("shl"), sym("rc"), 3]]
                            ],
                            [sym("tc-store"), sym("remset-buf"), 0],
                            [sym("tc-store"), sym("remset-cap"), 0]
                        ]
                    ],
                    [
                        sym("tc-store"),
                        sym("semi-size"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_actor_catch",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("sv"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122920]], 0]
                    ]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 122904]],
                    0,
                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904]], 0], 1]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63392]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504]], 0, 0],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]], 0], 0],
                    [sym("progn"), [sym("sys-void"), sym("exit_group"), 125], [sym("ret")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sv"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "acr_d_err_pfx"]],
                        [sym("call-void"), "rt_write_cstr", 2, sym("msg")],
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "acr_d_nl"]],
                        [sym("sys-void"), sym("exit_group"), 1],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 344]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 352]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 8]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 360]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 16]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 376]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 24]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 384]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 32]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 392]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 40]
                ],
                [sym("call-void"), "rt_sb_unlock_locks", sym("msg")],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("node"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("node"), 0], [sym("break")]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 400]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424]], 0]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("node"), 33554432]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0, 0],
                [
                    sym("let"),
                    [[sym("sblim"), sym("i64"), [sym("tc-load"), sym("sb-stack-limit")]]],
                    [
                        sym("if"),
                        [sym("!="), sym("sblim"), 0],
                        [
                            sym("progn"),
                            [sym("tc-store"), sym("sb-stack-limit"), 0],
                            [sym("sys-void"), sym("munmap"), [sym("-"), sym("sblim"), 131072], 16777216]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_acr_reclaim_heap_keep_rb", sym("tc")],
                [sym("hp-set"), [sym("tc-load"), sym("nursery-start")]],
                [sym("hl-set"), [sym("tc-load"), sym("nursery-end")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904]], 0, 0],
                [sym("call-void"), "rt_acr_actor_finish", 1],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_apply_list_entry",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122888]], 0]
                    ],
                    [sym("sv"), sym("ptr"), [sym("alloca"), 48]],
                    [sym("sw0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 224]],
                    [sym("sw1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 232]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 232, 0],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 224, 0],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 344]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    8,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 352]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    16,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 360]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    24,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 376]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    32,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 384]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    40,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 392]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc0"), 122920]],
                    0,
                    [sym("ptr->i64"), sym("sv")]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2],
                    [
                        sym("let"),
                        [[sym("kmsg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 112]]],
                        [sym("store"), sym("val"), [sym("i64->ptr"), sym("act")], 104, [None]],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 112, 0],
                        [sym("call-void"), "rt_acr_sarg_free", sym("kmsg")],
                        [sym("call-void"), "rt_acr_actor_finish", 1]
                    ]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc0"), 63392]],
                    0,
                    [sym("sym-addr"), "rt_acr_actor_catch"]
                ],
                [sym("tc-store"), sym("sandbox"), 0],
                [
                    sym("let*"),
                    [
                        [sym("fn"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("act")], 104]],
                        [sym("amsg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 112]]
                    ],
                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("act")], 104, [None]],
                    [
                        sym("let"),
                        [[sym("args"), sym("val"), [None]]],
                        [
                            sym("if"),
                            [sym("!="), sym("amsg"), 0],
                            [
                                sym("if"),
                                [sym("u<="), sym("amsg"), 15],
                                [
                                    sym("let"),
                                    [
                                        [sym("w0"), sym("i64"), sym("sw0")],
                                        [sym("w1"), sym("i64"), sym("sw1")],
                                        [sym("argc"), sym("i64"), [sym("and"), sym("amsg"), 3]],
                                        [sym("v0"), sym("val"), [None]]
                                    ],
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 112, 0],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("amsg"), 4], 0],
                                        [
                                            sym("let"),
                                            [[sym("p0"), sym("i64"), [sym("call"), "rt_alloc", 16]]],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("p0"), 0],
                                                [sym("call-void"), "rt_gc_oom"],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p0")], 0, 4168],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p0")], 8, sym("w0")],
                                                    [sym("set!"), sym("v0"), [sym("i64->val"), [sym("or"), sym("p0"), 5]]]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("set!"),
                                            sym("v0"),
                                            [sym("if"), [sym("=="), sym("w0"), 6], [sym("true")], [sym("i64->val"), sym("w0")]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("argc"), 1],
                                        [sym("set!"), sym("args"), [sym("call"), "rt_b_cons", sym("v0"), [None]]],
                                        [
                                            sym("let"),
                                            [[sym("v1"), sym("val"), [None]]],
                                            [
                                                sym("if"),
                                                [sym("!="), [sym("and"), sym("amsg"), 8], 0],
                                                [
                                                    sym("let"),
                                                    [[sym("p1"), sym("i64"), [sym("call"), "rt_alloc", 16]]],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("p1"), 0],
                                                        [sym("call-void"), "rt_gc_oom"],
                                                        [
                                                            sym("progn"),
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p1")], 0, 4168],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p1")], 8, sym("w1")],
                                                            [sym("set!"), sym("v1"), [sym("i64->val"), [sym("or"), sym("p1"), 5]]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("set!"),
                                                    sym("v1"),
                                                    [sym("if"), [sym("=="), sym("w1"), 6], [sym("true")], [sym("i64->val"), sym("w1")]]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("tail1"), sym("val"), [sym("call"), "rt_b_cons", sym("v1"), [None]]]],
                                                [sym("set!"), sym("args"), [sym("call"), "rt_b_cons", sym("v0"), sym("tail1")]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("dec"), sym("val")], [sym("ok"), sym("i64")]],
                                    [sym("call"), "rt_wire_decode", sym("amsg")],
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 112, 0],
                                    [sym("call-void"), "rt_acr_sarg_free", sym("amsg")],
                                    [sym("if"), [sym("!="), sym("ok"), 0], [sym("set!"), sym("args"), sym("dec")]]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("_ign"), sym("val"), [sym("call-rt"), "rt_apply_list", sym("fn"), sym("args")]]],
                            [sym("ret"), [None]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_actor_entry",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_acr_finish_handoff"],
            [
                sym("let"),
                [[sym("_res"), sym("val"), [sym("call"), "rt_acr_apply_list_entry"]]],
                [sym("call-void"), "rt_acr_actor_finish", 0],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_actor_finish",
            [[sym("err_in"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let*"),
                [
                    [sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122888]], 0]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("is_err"),
                            sym("i64"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("err_in"), 0],
                                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2]
                                ],
                                0,
                                1
                            ]
                        ],
                        [sym("pbatch"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 232]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("pbatch"), 0],
                        [
                            sym("progn"),
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 224, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 232, 0],
                            [sym("call-void"), "rt_w2p_msg_free", sym("pbatch")]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 63392]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122920]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122904]], 0, 1],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let"),
                            [
                                [
                                    sym("node"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 400]], 0]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("node"), 0], [sym("break")]],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("tc1"), 400]],
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424]], 0]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("node"), 33554432]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("sblim"), sym("i64"), [sym("tc-load"), sym("sb-stack-limit")]]],
                        [
                            sym("if"),
                            [sym("!="), sym("sblim"), 0],
                            [
                                sym("progn"),
                                [sym("tc-store"), sym("sb-stack-limit"), 0],
                                [sym("sys-void"), sym("munmap"), [sym("-"), sym("sblim"), 131072], 16777216]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69648]], 0], 0],
                        [sym("call-void"), "rt_w2p_sbin_release_all", 1],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69704]], 0], 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69704]], 0, 0]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69712]], 0], 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69712]], 0, 0]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69720]], 0], 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc1"), 0],
                            [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc1")],
                            [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc1")]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                            [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                            [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                            [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                            [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                            [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]],
                            [sym("rb"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                            [sym("rc"), sym("i64"), [sym("tc-load"), sym("remset-cap")]]
                        ],
                        [sym("hp-set"), 0],
                        [sym("hl-set"), 0],
                        [sym("tc-store"), sym("nursery-start"), 0],
                        [sym("tc-store"), sym("nursery-end"), 0],
                        [sym("tc-store"), sym("nursery-size"), 0],
                        [sym("tc-store"), sym("old-start"), 0],
                        [sym("tc-store"), sym("old-end"), 0],
                        [sym("tc-store"), sym("old-bump"), 0],
                        [sym("tc-store"), sym("old-alt-start"), 0],
                        [sym("tc-store"), sym("old-alt-end"), 0],
                        [sym("tc-store"), sym("remset-buf"), 0],
                        [sym("tc-store"), sym("remset-count"), 0],
                        [sym("tc-store"), sym("remset-cap"), 0],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("base_nsz"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                                ],
                                [sym("stk1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40]],
                                [sym("ssz1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48]],
                                [
                                    sym("slab1"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("stk1"), 0],
                                            [
                                                sym("!="),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0],
                                                0
                                            ]
                                        ],
                                        1,
                                        0
                                    ]
                                ],
                                [
                                    sym("cns"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("!="), sym("slab1"), 0],
                                        [sym("+"), [sym("+"), sym("stk1"), sym("ssz1")], 3456],
                                        [sym("+"), sym("tc1"), 123008]
                                    ]
                                ],
                                [sym("keep_ns"), sym("i64"), [sym("if"), [sym("=="), sym("ns"), sym("cns")], 1, 0]],
                                [
                                    sym("keep_rb"),
                                    sym("i64"),
                                    [sym("if"), [sym("=="), sym("rb"), [sym("+"), sym("cns"), sym("base_nsz")]], 1, 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("keep_ns"), 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122968]], 0, sym("ns")],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122968]], 0, 0],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("ns"), 0], [sym(">"), sym("nsz"), 0]],
                                        [sym("sys-void"), sym("munmap"), sym("ns"), sym("nsz")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("keep_rb"), 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122976]], 0, sym("rb")],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122976]], 0, 0],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("rb"), 0], [sym(">"), sym("rc"), 0]],
                                        [sym("sys-void"), sym("munmap"), sym("rb"), [sym("shl"), sym("rc"), 3]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                            [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("alt_s"), 0],
                                [sym("!="), sym("alt_s"), sym("os")],
                                [sym("!="), sym("alt_s"), sym("ns")],
                                [sym("u>"), sym("alt_e"), sym("alt_s")]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("is_err"), 0],
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2]
                        ],
                        [sym("set!"), sym("is_err"), 1]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc1"), 122928]],
                        0,
                        [sym("if"), [sym("=="), sym("is_err"), 0], 3, 4]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("w1"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 122896]], 0]
                            ],
                            [sym("sched_rsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w1")], 40]],
                            [sym("sched_tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w1")], 48]]
                        ],
                        [
                            sym("call-void"),
                            "rt_acr_ctx_switch",
                            [sym("+"), sym("act"), 24],
                            sym("sched_rsp"),
                            sym("sched_tc")
                        ]
                    ],
                    [sym("sys-void"), sym("exit_group"), 124],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_poll_slow",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("act"), 0],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122880]], 0, 1125899906842624],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904]], 0], 0],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122912]], 0, 1],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2],
                    [sym("progn"), [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]], [sym("ret")]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("w"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0]
                        ],
                        [sym("sched_rsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 40]],
                        [sym("sched_tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122912]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928]], 0, 1],
                    [
                        sym("call-void"),
                        "rt_acr_ctx_switch",
                        [sym("+"), sym("act"), 24],
                        sym("sched_rsp"),
                        sym("sched_tc")
                    ],
                    [sym("call-void"), "rt_acr_finish_handoff"],
                    [sym("ret")]
                ]
            ]
        ]
    ]

# Return Alien-S v2 routines implementing the 7 ACR actor ABI entries and mailbox recv engine.
# local
def xa_acr_rt_abi_routines():
    return [
        [
            sym("routine"),
            "rt_acr_park_evac",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("act"), 0],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248], 0]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0],
                        0
                    ],
                    [sym("ret")]
                ],
                [
                    sym("if"),
                    [
                        sym("<="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("stk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 40]],
                        [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 48]],
                        [sym("top"), sym("i64"), [sym("+"), [sym("+"), sym("stk"), sym("ssz")], 2560]],
                        [sym("cns"), sym("i64"), [sym("+"), sym("top"), 896]],
                        [
                            sym("nsz"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("stk"), 0], [sym("=="), sym("tc"), [sym("+"), sym("stk"), sym("ssz")]]],
                        [sym("ret")]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 168], 0],
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2]
                        ],
                        [sym("ret")]
                    ],
                    [sym("if"), [sym("=="), [sym("call"), "rt_acr_tc_clean", sym("tc")], 0], [sym("ret")]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16], sym("cns")],
                            [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 24],
                                [sym("+"), sym("cns"), sym("nsz")]
                            ],
                            [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 120],
                                [sym("+"), sym("cns"), sym("nsz")]
                            ],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 136], 512],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 64], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 96], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 280], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 480], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0], 0]
                        ],
                        [sym("ret")]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 344], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 352], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 360], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 376], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 384], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 392], 0]
                        ],
                        [sym("ret")]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("sv"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122920]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("u<"), sym("sv"), sym("stk")], [sym("u>"), [sym("+"), sym("sv"), 48], sym("top")]],
                            [sym("ret")]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 0], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 8], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 16], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 24], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 32], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 40], 0]
                            ],
                            [sym("ret")]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("used"), sym("i64"), [sym("-"), [sym("hp-get")], sym("cns")]],
                            [sym("fpv"), sym("i64"), [sym("fp-get")]],
                            [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("<"), sym("used"), 0],
                                [sym(">"), sym("used"), sym("nsz")],
                                [sym("u<="), sym("fpv"), sym("stk")],
                                [sym("u>="), sym("fpv"), sym("top")]
                            ],
                            [sym("ret")]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("os"), 0],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym(">"), sym("used"), 1024],
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 104], 0],
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 112], 0],
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 128], 0]
                                ],
                                [sym("ret")]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("u>"),
                                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56], sym("used")],
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48]
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("himg"), sym("i64"), [sym("if"), [sym("=="), sym("os"), 0], sym("used"), 0]],
                                [
                                    sym("need"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [
                                            sym("+"),
                                            [sym("+"), 64, sym("himg")],
                                            [sym("+"), 32, [sym("shl"), [sym("call"), "rt_acr_snap_nnz", sym("tc")], 3]]
                                        ],
                                        [sym("+"), [sym("-"), sym("top"), sym("fpv")], 256]
                                    ]
                                ],
                                [sym("cls"), sym("i64"), [sym("shr"), [sym("-"), sym("need"), 1], 6]]
                            ],
                            [sym("if"), [sym(">"), sym("cls"), 31], [sym("ret")]],
                            [
                                sym("let"),
                                [[sym("blk"), sym("i64"), [sym("call"), "rt_acr_cblk_alloc", sym("cls")]]],
                                [sym("if"), [sym("=="), sym("blk"), 0], [sym("ret")]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0, sym("cls")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24, 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("hlen"), sym("i64"), 0],
                                        [sym("remcnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 128]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym(">"), sym("used"), 0], [sym("!="), sym("remcnt"), 0]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("os"), 0],
                                            [sym("call-void"), "rt_gc_entry"],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("g0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 144]],
                                                    [sym("g1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 152]],
                                                    [sym("g2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 160]],
                                                    [sym("g3"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 168]]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40, [sym("+"), sym("blk"), 64]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56, [sym("+"), sym("blk"), 64]],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("tc")],
                                                    48,
                                                    [sym("+"), [sym("+"), sym("blk"), 64], sym("used")]
                                                ],
                                                [sym("call-void"), "rt_gc_entry"],
                                                [
                                                    sym("set!"),
                                                    sym("hlen"),
                                                    [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56], [sym("+"), sym("blk"), 64]]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 144, sym("g0")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 152, sym("g1")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 160, sym("g2")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 168, sym("g3")]
                                            ]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16, sym("hlen")],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("!="), [sym("hp-get")], sym("cns")],
                                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 128], 0]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24, 2]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 248, sym("blk")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_park_restore",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("act"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [[sym("blk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248]]],
                    [sym("if"), [sym("=="), sym("blk"), 0], [sym("ret")]],
                    [
                        sym("let"),
                        [
                            [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16]],
                            [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 24]],
                            [sym("ns"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16]],
                            [sym("ne"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 24]],
                            [sym("nb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16]]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("hlen"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("g0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 144]],
                                    [sym("g1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 152]],
                                    [sym("g2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 160]],
                                    [sym("g3"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 168]],
                                    [sym("nsz0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 32]],
                                    [sym("hb"), sym("i64"), [sym("+"), sym("blk"), 64]]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40, sym("ns")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56, sym("ns")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48, sym("ne")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16, sym("hb")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 24, [sym("+"), sym("hb"), sym("hlen")]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 32, sym("hlen")],
                                [sym("hp-set"), [sym("+"), sym("hb"), sym("hlen")]],
                                [sym("hl-set"), [sym("+"), sym("hb"), sym("hlen")]],
                                [sym("call-void"), "rt_gc_entry"],
                                [sym("set!"), sym("nb"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16, sym("ns")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 24, sym("ne")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 32, sym("nsz0")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 56, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 144, sym("g0")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 152, sym("g1")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 160, sym("g2")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 168, sym("g3")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym(">"), sym("hlen"), 0], [sym("=="), [sym("and"), sym("fl"), 2], 0]],
                            [sym("progn"), [sym("hp-set"), sym("nb")], [sym("hl-set"), sym("ne")]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 248, 0],
                        [sym("call-void"), "rt_acr_cblk_free", sym("blk")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_clock_now",
            [[sym("stc"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                [
                    sym("if"),
                    [
                        sym(">"),
                        sym("now"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126464]], 0]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126464]], 0, sym("now")]
                ],
                [sym("ret"), sym("now")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dl_after",
            [[sym("now"), sym("i64")], [sym("rel_ns"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<"), sym("now"), 0], [sym("ret"), 1]],
            [
                sym("if"),
                [sym(">"), sym("rel_ns"), [sym("-"), 9223372036854775807, sym("now")]],
                [sym("ret"), 9223372036854775807]
            ],
            [sym("ret"), [sym("+"), sym("now"), sym("rel_ns")]]
        ],
        [
            sym("routine"),
            "rt_acr_park_timer_locked",
            [[sym("w"), sym("i64")], [sym("act"), sym("i64")], [sym("park_dl"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym(">"), sym("park_dl"), 0],
                [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, sym("park_dl")],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144], 0],
                        [sym("ret"), [sym("call"), "rt_acr_timer_insert_locked", sym("w"), sym("act"), sym("park_dl")]]
                    ],
                    [sym("call-void"), "rt_acr_timer_update_locked", sym("w"), sym("act"), sym("park_dl")],
                    [sym("ret"), 1]
                ]
            ],
            [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
            [sym("if"), [sym(">"), sym("park_dl"), -2], [sym("ret"), 1]],
            [
                sym("let*"),
                [
                    [sym("stc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48]],
                    [
                        sym("n"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126472]], 0]
                    ],
                    [sym("rel"), sym("i64"), [sym("-"), -2, sym("park_dl")]],
                    [sym("tk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 144]]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("n"), 32],
                    [
                        sym("let"),
                        [
                            [
                                sym("dl"),
                                sym("i64"),
                                [sym("call"), "rt_acr_dl_after", [sym("call"), "rt_acr_clock_now", sym("stc")], sym("rel")]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, sym("dl")],
                        [sym("ret"), [sym("call"), "rt_acr_timer_insert_locked", sym("w"), sym("act"), sym("dl")]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("e"), sym("i64"), [sym("+"), [sym("+"), sym("stc"), 126488], [sym("shl"), sym("n"), 5]]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, -2],
                    [
                        sym("if"),
                        [sym("=="), sym("n"), 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126480]], 0, sym("tk")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 0, sym("act")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("e")],
                        8,
                        [sym("call"), "rt_acr_park_key", sym("act")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 16, sym("rel")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 24, sym("tk")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("stc"), 126472]],
                        0,
                        [sym("+"), sym("n"), 1]
                    ],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_park_key",
            [[sym("act"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [
                    sym("or"),
                    [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0], 32],
                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 120], 4294967295]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_arm_pending_locked",
            [
                [sym("w"), sym("i64")],
                [sym("stc"), sym("i64")],
                [sym("tk"), sym("i64")],
                [sym("all_p"), sym("i64")]
            ],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("n"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126472]], 0]
                    ],
                    [sym("i"), sym("i64"), 0],
                    [sym("kept"), sym("i64"), 0],
                    [sym("now"), sym("i64"), 0],
                    [sym("requeued"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("let*"),
                        [
                            [sym("e"), sym("i64"), [sym("+"), [sym("+"), sym("stc"), 126488], [sym("shl"), sym("i"), 5]]],
                            [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16], 4],
                                [
                                    sym("=="),
                                    [sym("call"), "rt_acr_park_key", sym("act")],
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 8]
                                ],
                                [
                                    sym("=="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 8],
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 72]
                                ],
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128], -2],
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 144], 0]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("!="), sym("all_p"), 0],
                                    [
                                        sym(">="),
                                        [sym("-"), sym("tk"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("e"), 24]], 0]],
                                        2
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("now"), 0],
                                        [sym("set!"), sym("now"), [sym("call"), "rt_acr_clock_now", sym("stc")]]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("dl"),
                                                sym("i64"),
                                                [
                                                    sym("call"),
                                                    "rt_acr_dl_after",
                                                    sym("now"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16]
                                                ]
                                            ]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, sym("dl")],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("call"), "rt_acr_timer_insert_locked", sym("w"), sym("act"), sym("dl")], 0],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                                                [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                [sym("set!"), sym("requeued"), 1]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("ke"), sym("i64"), [sym("+"), [sym("+"), sym("stc"), 126488], [sym("shl"), sym("kept"), 5]]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("ke"), sym("e")],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ke")], 0, sym("act")],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ke")],
                                                8,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 8]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ke")],
                                                16,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ke")],
                                                24,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 24]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("kept"), [sym("+"), sym("kept"), 1]]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126472]], 0, sym("kept")],
                [
                    sym("if"),
                    [sym("!="), sym("kept"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("stc"), 126480]],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126512]], 0]
                    ]
                ],
                [sym("ret"), sym("requeued"), sym("now")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_recv_mbox_impl",
            [[sym("dl_ns"), sym("i64")]],
            sym("->"),
            [sym("val"), sym("i64")],
            [
                sym("let"),
                [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                    sym("let*"),
                    [
                        [
                            sym("act0"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122888]], 0]
                        ],
                        [sym("is_green"), sym("i64"), [sym("if"), [sym("!="), sym("act0"), 0], 1, 0]],
                        [
                            sym("act"),
                            sym("i64"),
                            [sym("if"), [sym("!="), sym("act0"), 0], sym("act0"), [sym("call"), "rt_acr_current_actor"]]
                        ],
                        [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                    ],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("is_green"), 0],
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2]
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]],
                                [sym("ret"), [None], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("is_green"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("hw"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122960]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("hw"), 0],
                                    [
                                        sym("let"),
                                        [[sym("word"), sym("i64"), [sym("xor"), sym("hw"), 3]]],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122960]], 0, 0],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("and"), sym("word"), 7], 0],
                                            [sym("ret"), [sym("i64->val"), sym("word")], 1]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("and"), sym("word"), 7], 2],
                                            [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")], 1]
                                        ],
                                        [
                                            sym("ret"),
                                            [sym("if"), [sym("=="), sym("word"), 6], [sym("true")], [sym("i64->val"), sym("word")]],
                                            1
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("sp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 232]]],
                            [
                                sym("if"),
                                [sym("!="), sym("sp"), 0],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ri"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24]],
                                        [
                                            sym("word"),
                                            sym("i64"),
                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("sp")], sym("ri"), 8, 40]
                                        ],
                                        [sym("next_i"), sym("i64"), [sym("+"), sym("ri"), 1]],
                                        [sym("p_car"), sym("i64"), 0],
                                        [sym("p_cdr"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("word"), 4],
                                        [
                                            sym("progn"),
                                            [
                                                sym("set!"),
                                                sym("p_car"),
                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("sp")], [sym("+"), sym("ri"), 1], 8, 40]
                                            ],
                                            [
                                                sym("set!"),
                                                sym("p_cdr"),
                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("sp")], [sym("+"), sym("ri"), 2], 8, 40]
                                            ],
                                            [sym("set!"), sym("next_i"), [sym("+"), sym("ri"), 3]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("next_i"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 32]],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24, sym("next_i")],
                                            [
                                                sym("store-rel"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("act")],
                                                224,
                                                [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 224], 1]
                                            ]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 224, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 232, 0],
                                            [sym("call-void"), "rt_w2p_msg_free", sym("sp")]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("word"), 4],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("vc"),
                                                    sym("val"),
                                                    [sym("if"), [sym("=="), sym("p_car"), 6], [sym("true")], [sym("i64->val"), sym("p_car")]]
                                                ],
                                                [
                                                    sym("vd"),
                                                    sym("val"),
                                                    [sym("if"), [sym("=="), sym("p_cdr"), 6], [sym("true")], [sym("i64->val"), sym("p_cdr")]]
                                                ]
                                            ],
                                            [sym("ret"), [sym("call"), "rt_b_cons", sym("vc"), sym("vd")], 1]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), sym("word"), 7], 2],
                                        [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")], 1]
                                    ],
                                    [
                                        sym("ret"),
                                        [sym("if"), [sym("=="), sym("word"), 6], [sym("true")], [sym("i64->val"), sym("word")]],
                                        1
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]],
                                [sym("m"), sym("i64"), 0],
                                [sym("mseq"), sym("i64"), 0]
                            ],
                            [sym("call-void"), "rt_spin_lock", sym("mlk")],
                            [
                                sym("let"),
                                [[sym("inline_word"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 200]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("inline_word"), 0],
                                    [
                                        sym("let"),
                                        [[sym("word"), sym("i64"), [sym("xor"), sym("inline_word"), 3]]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200, 0],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("act")],
                                            168,
                                            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168], 1]
                                        ],
                                        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("and"), sym("word"), 7], 0],
                                            [sym("ret"), [sym("i64->val"), sym("word")], 1]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("and"), sym("word"), 7], 2],
                                            [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")], 1]
                                        ],
                                        [
                                            sym("ret"),
                                            [sym("if"), [sym("=="), sym("word"), 6], [sym("true")], [sym("i64->val"), sym("word")]],
                                            1
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 72]],
                            [
                                sym("if"),
                                [sym("!="), sym("m"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("detach"), sym("i64"), 1],
                                        [
                                            sym("immediate"),
                                            sym("i64"),
                                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16], [sym("shl"), 1, 59]]
                                        ],
                                        [sym("word"), sym("i64"), 0],
                                        [sym("p_car"), sym("i64"), 0],
                                        [sym("p_cdr"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("act")],
                                        168,
                                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168], 1]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("immediate"), 0],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("ri"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 24]],
                                                [sym("next_i"), sym("i64"), [sym("+"), sym("ri"), 1]]
                                            ],
                                            [
                                                sym("set!"),
                                                sym("word"),
                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("m")], sym("ri"), 8, 40]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("word"), 4],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("set!"),
                                                        sym("p_car"),
                                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("m")], [sym("+"), sym("ri"), 1], 8, 40]
                                                    ],
                                                    [
                                                        sym("set!"),
                                                        sym("p_cdr"),
                                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("m")], [sym("+"), sym("ri"), 2], 8, 40]
                                                    ],
                                                    [sym("set!"), sym("next_i"), [sym("+"), sym("ri"), 3]]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("<"), sym("next_i"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 32]],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("end"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 32]],
                                                        [sym("j"), sym("i64"), sym("next_i")],
                                                        [sym("k"), sym("i64"), 0]
                                                    ],
                                                    [
                                                        sym("while"),
                                                        [sym("<"), sym("j"), sym("end")],
                                                        [
                                                            sym("set!"),
                                                            sym("j"),
                                                            [
                                                                sym("+"),
                                                                sym("j"),
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("m")], sym("j"), 8, 40], 4],
                                                                    3,
                                                                    1
                                                                ]
                                                            ]
                                                        ],
                                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                    ],
                                                    [
                                                        sym("store"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), sym("act")],
                                                        168,
                                                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168], sym("k")]
                                                    ],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 224, sym("k")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 24, sym("next_i")],
                                                    [sym("set!"), sym("detach"), 2]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("detach"), 0],
                                        [
                                            sym("let"),
                                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]]],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 72, sym("nxt")],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("nxt"), 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 80, 0]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("immediate"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("detach"), 2],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 232, sym("m")]
                                            ],
                                            [sym("if"), [sym("=="), sym("detach"), 1], [sym("call-void"), "rt_w2p_msg_free", sym("m")]],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("word"), 4],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("vc"),
                                                            sym("val"),
                                                            [sym("if"), [sym("=="), sym("p_car"), 6], [sym("true")], [sym("i64->val"), sym("p_car")]]
                                                        ],
                                                        [
                                                            sym("vd"),
                                                            sym("val"),
                                                            [sym("if"), [sym("=="), sym("p_cdr"), 6], [sym("true")], [sym("i64->val"), sym("p_cdr")]]
                                                        ]
                                                    ],
                                                    [sym("ret"), [sym("call"), "rt_b_cons", sym("vc"), sym("vd")], 1]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("and"), sym("word"), 7], 2],
                                                [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")], 1]
                                            ],
                                            [
                                                sym("ret"),
                                                [sym("if"), [sym("=="), sym("word"), 6], [sym("true")], [sym("i64->val"), sym("word")]],
                                                1
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("mseq"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 152]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("m"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("is_green"), 0], [sym("=="), sym("dl_ns"), -1]],
                                        [sym("if"), [sym("!="), [sym("call"), "rt_acr_try_recv_handoff", sym("act")], 0], [sym("continue")]],
                                        [sym("call-void"), "rt_spin_unlock", sym("mlk")]
                                    ],
                                    [sym("if"), [sym("=="), sym("dl_ns"), 0], [sym("ret"), [None], 0]],
                                    [
                                        sym("let"),
                                        [[sym("now"), sym("i64"), 0]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("is_green"), 0],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("dl_ns"), -1],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("stc"),
                                                            sym("i64"),
                                                            [
                                                                sym("load"),
                                                                sym("i64"),
                                                                [
                                                                    sym("i64->ptr"),
                                                                    [
                                                                        sym("+"),
                                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0],
                                                                        48
                                                                    ]
                                                                ],
                                                                0
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("=="), sym("is_green"), 2],
                                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 128], -1]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 128, 0],
                                                            [sym("ret"), [None], 0]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), sym("dl_ns"), -1],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("is_green"), 2],
                                                            [
                                                                sym("set!"),
                                                                sym("dl_ns"),
                                                                [
                                                                    sym("call"),
                                                                    "rt_acr_dl_after",
                                                                    [sym("call"), "rt_acr_clock_now", sym("stc")],
                                                                    [sym("-"), -2, sym("dl_ns")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym(">="),
                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("stc"), 126464]], 0],
                                                                    sym("dl_ns")
                                                                ],
                                                                [sym("ret"), [None], 0]
                                                            ],
                                                            [sym("set!"), sym("now"), [sym("call"), "rt_acr_clock_now", sym("stc")]],
                                                            [
                                                                sym("if"),
                                                                [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl_ns")]],
                                                                [sym("ret"), [None], 0]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym(">"), sym("dl_ns"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("set!"), sym("now"), [sym("call"), "rt_w1s_now_ns"]],
                                                    [
                                                        sym("if"),
                                                        [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl_ns")]],
                                                        [sym("ret"), [None], 0]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("is_green"), 0],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                                    [
                                                        sym("w"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0]
                                                    ],
                                                    [sym("sched_rsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 40]],
                                                    [sym("sched_tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 48]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0], 0],
                                                    [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym(">"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0],
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0]
                                                    ],
                                                    [sym("call-void"), "rt_acr_park_evac"]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122928]], 0, 6],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122936]], 0, sym("dl_ns")],
                                                [
                                                    sym("call-void"),
                                                    "rt_acr_ctx_switch",
                                                    [sym("+"), sym("act"), 24],
                                                    sym("sched_rsp"),
                                                    sym("sched_tc")
                                                ],
                                                [sym("call-void"), "rt_acr_finish_handoff"],
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 248], 0],
                                                    [sym("call-void"), "rt_acr_park_restore"]
                                                ],
                                                [sym("set!"), sym("tc0"), [sym("tc-load"), sym("base")]],
                                                [sym("set!"), sym("is_green"), 2]
                                            ],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_acr_sim_release"],
                                                [
                                                    sym("let"),
                                                    [[sym("sp"), sym("i64"), 0]],
                                                    [
                                                        sym("while"),
                                                        [
                                                            sym("and"),
                                                            [sym("<"), sym("sp"), 4096],
                                                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 168], 0]
                                                        ],
                                                        [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1]]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), sym("sp"), 4096],
                                                        [
                                                            sym("progn"),
                                                            [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("act")], 120, 1],
                                                            [
                                                                sym("if"),
                                                                [sym(">"), sym("dl_ns"), 0],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("rem"), sym("i64"), [sym("-"), sym("dl_ns"), sym("now")]],
                                                                        [sym("sec"), sym("i64"), [sym("udiv"), sym("rem"), 1000000000]],
                                                                        [sym("nsec"), sym("i64"), [sym("-"), sym("rem"), [sym("*"), sym("sec"), 1000000000]]],
                                                                        [sym("tsp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]
                                                                    ],
                                                                    [sym("store"), sym("i64"), sym("tsp"), 0, sym("sec")],
                                                                    [sym("store"), sym("i64"), sym("tsp"), 8, sym("nsec")],
                                                                    [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 152], 128, sym("mseq"), sym("ts_i"), 0, 0]
                                                                ],
                                                                [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 152], 128, sym("mseq"), 0, 0, 0]
                                                            ],
                                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 120, 0]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("continue")]
                                ]
                            ],
                            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                            [
                                sym("if"),
                                [
                                    sym("!="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16], [sym("shl"), 1, 57]],
                                    0
                                ],
                                [
                                    sym("let"),
                                    [[sym("av"), sym("val"), [sym("call"), "rt_acr_mv_adopt", sym("m")]]],
                                    [sym("ret"), sym("av"), 1]
                                ]
                            ],
                            [
                                sym("let-mv"),
                                [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
                                [sym("call"), "rt_wire_decode", sym("m")],
                                [sym("call-void"), "rt_w2p_msg_free", sym("m")],
                                [
                                    sym("let"),
                                    [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69720]], 0], 0],
                                        [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc1")]
                                    ]
                                ],
                                [sym("if"), [sym("!="), sym("ok"), 0], [sym("ret"), sym("mv"), 1]]
                            ]
                        ]
                    ],
                    [sym("ret"), [None], 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_self",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [
                        sym("nid"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                    ],
                    [
                        sym("lid"),
                        sym("i64"),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0], 4294967295]
                    ],
                    [sym("raw"), sym("i64"), [sym("or"), [sym("shl"), sym("nid"), 32], sym("lid")]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("p"), 0],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [None]]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0, 4168],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, sym("raw")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_spawn",
            [[sym("fn"), sym("val")], [sym("args"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_spawn_err"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7], 4],
                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_inited"]], 0], 0],
                [sym("call-void"), "rt_acr_ensure_sched"]
            ],
            [
                sym("let*"),
                [
                    [sym("fn_keep"), sym("val"), sym("fn")],
                    [sym("args_keep"), sym("val"), sym("args")],
                    [sym("lid"), sym("i64"), [sym("call"), "rt_w2p_alloc_local_id"]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("lid"), 0], [sym("u>="), sym("lid"), 4294967295]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_id_ovf"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("nid"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                        ],
                        [
                            sym("raw_pid"),
                            sym("i64"),
                            [sym("or"), [sym("shl"), sym("nid"), 32], [sym("and"), sym("lid"), 4294967295]]
                        ],
                        [sym("pid_p"), sym("i64"), [sym("call"), "rt_alloc", 16]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("pid_p"), 0],
                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [None]]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pid_p")], 0, 4168],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pid_p")], 8, sym("raw_pid")],
                    [
                        sym("let"),
                        [[sym("pid_val"), sym("val"), [sym("i64->val"), [sym("or"), sym("pid_p"), 5]]]],
                        [
                            sym("let-mv"),
                            [[sym("stag"), sym("i64")], [sym("sw0"), sym("i64")], [sym("sw1"), sym("i64")]],
                            [sym("call"), "rt_acr_sarg_try_inline", sym("args_keep")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("amsg"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym(">="), sym("stag"), 0],
                                            sym("stag"),
                                            [sym("call"), "rt_wire_encode", sym("args_keep"), 256]
                                        ]
                                    ],
                                    [
                                        sym("max_l"),
                                        sym("i64"),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_max_live"]], 0]
                                    ],
                                    [
                                        sym("prev_l"),
                                        sym("i64"),
                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0, 1]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym(">="), sym("prev_l"), sym("max_l")],
                                    [
                                        sym("progn"),
                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0, -1],
                                        [sym("if"), [sym("u>"), sym("amsg"), 15], [sym("call-void"), "rt_w2p_msg_free", sym("amsg")]],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_max_live"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("nw"),
                                            sym("i64"),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nworkers"]], 0]
                                        ],
                                        [
                                            sym("warr"),
                                            sym("i64"),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                                        ],
                                        [
                                            sym("cur_w"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0]
                                        ],
                                        [
                                            sym("widx"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("!="), sym("cur_w"), 0],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 72],
                                                0
                                            ]
                                        ],
                                        [sym("moff"), sym("i64"), [sym("if"), [sym("!="), sym("cur_w"), 0], 152, 56]]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym(">"), sym("nw"), 1],
                                            [
                                                sym("or"),
                                                [sym("=="), sym("cur_w"), 0],
                                                [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 152], 64]
                                            ]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("s"),
                                                    sym("i64"),
                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rr_seed"]], 0, 1]
                                                ],
                                                [sym("i1"), sym("i64"), [sym("urem"), sym("s"), sym("nw")]],
                                                [sym("h"), sym("i64"), [sym("shr"), [sym("*"), sym("s"), 2654435761], 16]],
                                                [
                                                    sym("i2"),
                                                    sym("i64"),
                                                    [
                                                        sym("urem"),
                                                        [sym("+"), [sym("+"), sym("i1"), 1], [sym("urem"), sym("h"), [sym("-"), sym("nw"), 1]]],
                                                        sym("nw")
                                                    ]
                                                ],
                                                [
                                                    sym("l1"),
                                                    sym("i64"),
                                                    [
                                                        sym("load-acq"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), [sym("+"), sym("warr"), [sym("*"), sym("i1"), 192]]],
                                                        sym("moff")
                                                    ]
                                                ],
                                                [
                                                    sym("l2"),
                                                    sym("i64"),
                                                    [
                                                        sym("load-acq"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), [sym("+"), sym("warr"), [sym("*"), sym("i2"), 192]]],
                                                        sym("moff")
                                                    ]
                                                ],
                                                [sym("pick"), sym("i64"), [sym("if"), [sym("<="), sym("l1"), sym("l2")], sym("i1"), sym("i2")]]
                                            ],
                                            [
                                                sym("set!"),
                                                sym("widx"),
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym("!="), sym("cur_w"), 0], [sym("=="), sym("pick"), sym("widx")]],
                                                    [sym("urem"), [sym("+"), sym("pick"), 1], sym("nw")],
                                                    sym("pick")
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("w"), sym("i64"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192]]],
                                            [
                                                sym("stk_bytes"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_stack_bytes"]], 0]
                                            ],
                                            [
                                                sym("nur_bytes"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_nursery_bytes"]], 0]
                                            ],
                                            [
                                                sym("slab"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_slab_enabled"]], 0]
                                            ],
                                            [sym("stk"), sym("i64"), 0],
                                            [sym("tc"), sym("i64"), 0],
                                            [sym("ns0"), sym("i64"), 0],
                                            [sym("rb0"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("=="), sym("slab"), 0],
                                                [
                                                    sym(">"),
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_pool_cap"]], 0],
                                                    0
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("pk"), sym("i64"), 0]],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("pk"), sym("nw")],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("pw"),
                                                                sym("i64"),
                                                                [
                                                                    sym("+"),
                                                                    sym("warr"),
                                                                    [sym("*"), [sym("urem"), [sym("+"), sym("widx"), sym("pk")], sym("nw")], 192]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("pw")], 136], 0],
                                                            [
                                                                sym("let-mv"),
                                                                [
                                                                    [sym("ptc"), sym("i64")],
                                                                    [sym("psb"), sym("i64")],
                                                                    [sym("pns"), sym("i64")],
                                                                    [sym("prb"), sym("i64")]
                                                                ],
                                                                [sym("call"), "rt_acr_pool_pop", sym("pw"), sym("stk_bytes")],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), sym("ptc"), 0],
                                                                    [
                                                                        sym("progn"),
                                                                        [sym("set!"), sym("tc"), sym("ptc")],
                                                                        [sym("set!"), sym("stk"), sym("psb")],
                                                                        [sym("set!"), sym("ns0"), sym("pns")],
                                                                        [sym("set!"), sym("rb0"), sym("prb")],
                                                                        [sym("break")]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("set!"), sym("pk"), [sym("+"), sym("pk"), 1]]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("=="), sym("tc"), 0],
                                                [
                                                    sym("or"),
                                                    [sym("=="), sym("slab"), 0],
                                                    [
                                                        sym("<="),
                                                        sym("prev_l"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("let-mv"),
                                                [
                                                    [sym("astk"), sym("i64")],
                                                    [sym("atc"), sym("i64")],
                                                    [sym("ans"), sym("i64")],
                                                    [sym("arb"), sym("i64")]
                                                ],
                                                [sym("call"), "rt_acr_alloc_actor_region"],
                                                [sym("set!"), sym("stk"), sym("astk")],
                                                [sym("set!"), sym("tc"), sym("atc")],
                                                [sym("set!"), sym("ns0"), sym("ans")],
                                                [sym("set!"), sym("rb0"), sym("arb")],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("stk"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0, -1],
                                                        [sym("if"), [sym("u>"), sym("amsg"), 15], [sym("call-void"), "rt_w2p_msg_free", sym("amsg")]],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_spawn_err"]],
                                                        [sym("ret"), [None]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("slab"), 0],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("ns0"), [sym("+"), sym("tc"), 123008]],
                                                [sym("set!"), sym("rb0"), [sym("+"), sym("ns0"), sym("nur_bytes")]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), [sym("call"), "rt_acr_fn_needs_tc", sym("fn_keep")], 0],
                                                [
                                                    sym("progn"),
                                                    [sym("set!"), sym("tc"), [sym("call"), "rt_acr_tc_fresh"]],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("tc"), 0],
                                                        [
                                                            sym("progn"),
                                                            [
                                                                sym("call-void"),
                                                                "rt_acr_free_actor_region",
                                                                sym("stk"),
                                                                0,
                                                                sym("ns0"),
                                                                sym("rb0"),
                                                                sym("stk_bytes")
                                                            ],
                                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0, -1],
                                                            [sym("if"), [sym("u>"), sym("amsg"), 15], [sym("call-void"), "rt_w2p_msg_free", sym("amsg")]],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_spawn_err"]],
                                                            [sym("ret"), [None]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("c_fn"), sym("val"), sym("fn_keep")],
                                                [sym("cap_b"), sym("i64"), 0],
                                                [sym("cap_bump"), sym("i64"), 0],
                                                [sym("cap_e"), sym("i64"), 0]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("=="), sym("slab"), 0], [sym("!="), sym("tc"), 0]],
                                                [
                                                    sym("let-mv"),
                                                    [
                                                        [sym("cf"), sym("val")],
                                                        [sym("cb"), sym("i64")],
                                                        [sym("cbump"), sym("i64")],
                                                        [sym("ce"), sym("i64")]
                                                    ],
                                                    [sym("call"), "rt_w2p_copy_capture", sym("fn_keep"), sym("tc")],
                                                    [sym("set!"), sym("c_fn"), sym("cf")],
                                                    [sym("set!"), sym("cap_b"), sym("cb")],
                                                    [sym("set!"), sym("cap_bump"), sym("cbump")],
                                                    [sym("set!"), sym("cap_e"), sym("ce")]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("act"),
                                                        sym("i64"),
                                                        [sym("if"), [sym("<"), sym("cap_b"), 0], 0, [sym("call"), "rt_acr_desc_alloc"]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("act"), 0],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("tc"), 0],
                                                            [
                                                                sym("progn"),
                                                                [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                                                                [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                                                                [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                                                                [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                                                                [sym("if"), [sym("!="), sym("slab"), 0], [sym("call-void"), "rt_acr_tc_put", sym("tc")]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym(">"), sym("cap_b"), 0],
                                                            [sym("sys-void"), sym("munmap"), sym("cap_b"), [sym("-"), sym("cap_e"), sym("cap_b")]]
                                                        ],
                                                        [
                                                            sym("call-void"),
                                                            "rt_acr_free_actor_region",
                                                            sym("stk"),
                                                            sym("tc"),
                                                            sym("ns0"),
                                                            sym("rb0"),
                                                            sym("stk_bytes")
                                                        ],
                                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_live_actors"]], 0, -1],
                                                        [sym("if"), [sym("u>"), sym("amsg"), 15], [sym("call-void"), "rt_w2p_msg_free", sym("amsg")]],
                                                        [
                                                            sym("if"),
                                                            [sym("<"), sym("cap_b"), 0],
                                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_cap_err"]],
                                                            [sym("call-void"), "rt_gc_oom"]
                                                        ],
                                                        [sym("ret"), [None]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym(">"), sym("cap_b"), 0],
                                                    [
                                                        sym("let"),
                                                        [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]],
                                                        [sym("store"), sym("i64"), sym("tp"), 40, sym("cap_b")],
                                                        [sym("store"), sym("i64"), sym("tp"), 48, sym("cap_e")],
                                                        [sym("store"), sym("i64"), sym("tp"), 56, sym("cap_bump")],
                                                        [sym("store"), sym("i64"), sym("tp"), 64, 0],
                                                        [sym("store"), sym("i64"), sym("tp"), 72, 0]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("u>"), sym("amsg"), 15],
                                                    [sym("set!"), sym("amsg"), [sym("call"), "rt_acr_sarg_compact", sym("amsg")]]
                                                ],
                                                [
                                                    sym("let"),
                                                    [[sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]],
                                                    [sym("store"), sym("i64"), sym("ap"), 0, sym("lid")],
                                                    [sym("store"), sym("i64"), sym("ap"), 8, sym("widx")],
                                                    [sym("store"), sym("i64"), sym("ap"), 16, 0],
                                                    [sym("store"), sym("i64"), sym("ap"), 32, sym("tc")],
                                                    [sym("store"), sym("i64"), sym("ap"), 40, sym("stk")],
                                                    [sym("store"), sym("i64"), sym("ap"), 48, sym("stk_bytes")],
                                                    [sym("store-rel"), sym("i64"), sym("ap"), 88, 1],
                                                    [sym("store"), sym("val"), sym("ap"), 104, sym("c_fn")],
                                                    [sym("store"), sym("i64"), sym("ap"), 112, sym("amsg")],
                                                    [
                                                        sym("if"),
                                                        [sym("and"), [sym("!="), sym("amsg"), 0], [sym("u<="), sym("amsg"), 15]],
                                                        [
                                                            sym("progn"),
                                                            [sym("store"), sym("i64"), sym("ap"), 224, sym("sw0")],
                                                            [sym("store"), sym("i64"), sym("ap"), 232, sym("sw1")]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("slab"), 0],
                                                        [sym("store"), sym("i64"), sym("ap"), 24, 0],
                                                        [
                                                            sym("let"),
                                                            [
                                                                [
                                                                    sym("srsp"),
                                                                    sym("i64"),
                                                                    [sym("call"), "rt_acr_init_tc", sym("act"), sym("w"), sym("ns0"), sym("rb0")]
                                                                ]
                                                            ],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 24, sym("srsp")]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("cur_w"), 0],
                                                    [
                                                        sym("let"),
                                                        [[sym("old_cached"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 104]]],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 208, 2],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 104, sym("act")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 112, sym("lid")],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("old_cached"), 0],
                                                            [sym("call-void"), "rt_acr_desc_release", sym("old_cached")]
                                                        ]
                                                    ]
                                                ],
                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("w")], 56, 1],
                                                [sym("call-void"), "rt_acr_tbl_insert", sym("act")],
                                                [sym("call-void"), "rt_spin_lock", sym("w")],
                                                [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("sim_main"),
                                                            sym("b1"),
                                                            [
                                                                sym("and"),
                                                                [
                                                                    sym("!="),
                                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_seed"]], 0],
                                                                    0
                                                                ],
                                                                [
                                                                    sym("=="),
                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122888]], 0],
                                                                    0
                                                                ],
                                                                [
                                                                    sym("=="),
                                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sim_started"]], 0],
                                                                    0
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("queued"),
                                                            sym("b1"),
                                                            [
                                                                sym("!="),
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 8],
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 16]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("wake"),
                                                                sym("i64"),
                                                                [
                                                                    sym("if"),
                                                                    [sym("or"), sym("sim_main"), [sym("=="), sym("w"), sym("cur_w")]],
                                                                    0,
                                                                    [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]
                                                                ]
                                                            ]
                                                        ],
                                                        [sym("call-void"), "rt_spin_unlock", sym("w")],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("wake"), 0],
                                                            [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("wake")]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("or"), sym("queued"), [sym("=="), sym("wake"), 0]],
                                                            [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                                                        ]
                                                    ]
                                                ],
                                                [sym("ret"), sym("pid_val")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_send",
            [[sym("pid"), sym("val")], [sym("msg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), [sym("val->i64"), sym("pid")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wp"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 0], 248],
                            72
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("raw_pid"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_w2p_enter_multicore"]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("cur_tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                            [
                                sym("cur_act"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122888]], 0]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("cur_act"), 0], [sym("call"), "rt_acr_current_actor"]],
                        [
                            sym("let"),
                            [
                                [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32]],
                                [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295]],
                                [
                                    sym("my_node"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0]],
                                [sym("tailcall"), "rt_acr_node_send_remote", sym("raw_pid"), sym("dst_node"), sym("msg")]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("mw"), sym("i64"), [sym("val->i64"), sym("msg")]],
                                    [sym("pair_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                    [sym("imm"), sym("i64"), 1],
                                    [sym("enc"), sym("i64"), 0]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("and"), sym("mw"), 7], 0],
                                    [sym("set!"), sym("enc"), sym("mw")],
                                    [
                                        sym("let"),
                                        [[sym("true_w"), sym("i64"), [sym("val->i64"), [sym("true")]]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("or"),
                                                [sym("=="), [sym("and"), sym("mw"), 7], 3],
                                                [sym("=="), sym("mw"), 7],
                                                [sym("=="), sym("mw"), sym("true_w")]
                                            ],
                                            [sym("set!"), sym("enc"), [sym("if"), [sym("=="), sym("mw"), sym("true_w")], 6, sym("mw")]],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("imm"), 0],
                                                [
                                                    sym("if"),
                                                    [sym("=="), [sym("and"), sym("mw"), 7], 1],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [sym("cw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("mw"), 1]], 8]],
                                                            [sym("dw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("mw"), 1]], 16]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [
                                                                    sym("or"),
                                                                    [sym("=="), [sym("and"), sym("cw"), 7], 0],
                                                                    [sym("=="), [sym("and"), sym("cw"), 7], 3],
                                                                    [sym("=="), sym("cw"), 7],
                                                                    [sym("=="), sym("cw"), sym("true_w")]
                                                                ],
                                                                [
                                                                    sym("or"),
                                                                    [sym("=="), [sym("and"), sym("dw"), 7], 0],
                                                                    [sym("=="), [sym("and"), sym("dw"), 7], 3],
                                                                    [sym("=="), sym("dw"), 7],
                                                                    [sym("=="), sym("dw"), sym("true_w")]
                                                                ]
                                                            ],
                                                            [
                                                                sym("progn"),
                                                                [
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), sym("pair_buf")],
                                                                    0,
                                                                    [sym("if"), [sym("=="), sym("cw"), sym("true_w")], 6, sym("cw")]
                                                                ],
                                                                [
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), sym("pair_buf")],
                                                                    8,
                                                                    [sym("if"), [sym("=="), sym("dw"), sym("true_w")], 6, sym("dw")]
                                                                ],
                                                                [sym("set!"), sym("imm"), 2],
                                                                [sym("set!"), sym("enc"), sym("pair_buf")]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("imm"), 0],
                                                    [sym("set!"), sym("enc"), [sym("call"), "rt_wire_encode", sym("msg"), 256]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("is_main"), sym("b1"), [sym("=="), sym("dst_local"), 1]],
                                        [
                                            sym("ac"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("not"), sym("is_main")], [sym("!="), sym("cur_act"), 0]],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122944]], 0],
                                                0
                                            ]
                                        ],
                                        [
                                            sym("ac_hit"),
                                            sym("b1"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("ac"), 0],
                                                [
                                                    sym("=="),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122952]], 0],
                                                    sym("dst_local")
                                                ],
                                                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ac")], 88], 0]
                                            ]
                                        ],
                                        [
                                            sym("cur_w"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [sym("not"), sym("is_main")],
                                                    [sym("not"), sym("ac_hit")],
                                                    [sym("!="), sym("cur_act"), 0]
                                                ],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122896]], 0],
                                                0
                                            ]
                                        ],
                                        [
                                            sym("wc"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("!="), sym("cur_w"), 0],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 104],
                                                0
                                            ]
                                        ],
                                        [
                                            sym("wc_hit"),
                                            sym("b1"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("wc"), 0],
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 112], sym("dst_local")],
                                                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("wc")], 88], 0]
                                            ]
                                        ],
                                        [sym("cache_hit"), sym("b1"), [sym("or"), sym("ac_hit"), sym("wc_hit")]],
                                        [
                                            sym("act"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                sym("is_main"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_main_act"]], 0],
                                                [
                                                    sym("if"),
                                                    sym("ac_hit"),
                                                    sym("ac"),
                                                    [sym("if"), sym("wc_hit"), sym("wc"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]
                                                ]
                                            ]
                                        ],
                                        [sym("dres"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("act"), 0],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("dres"), [sym("call"), "rt_acr_deliver_msg", sym("act"), sym("enc"), sym("imm")]],
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("not"), sym("is_main")], [sym("not"), sym("cache_hit")]],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("cur_act"), 0],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("old_ac"),
                                                                sym("i64"),
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122944]], 0]
                                                            ]
                                                        ],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122944]], 0, sym("act")],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), [sym("+"), sym("cur_tc"), 122952]],
                                                            0,
                                                            sym("dst_local")
                                                        ],
                                                        [sym("if"), [sym("!="), sym("old_ac"), 0], [sym("call-void"), "rt_acr_desc_release", sym("old_ac")]]
                                                    ],
                                                    [sym("call-void"), "rt_acr_desc_release", sym("act")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("<="), sym("dres"), 0], [sym("=="), sym("imm"), 0]],
                                        [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("dres"), -2],
                                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [None]]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("dres"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_mbox_full"]],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [sym("ret"), sym("msg")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_mv_detach",
            [[sym("msg"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("mw"), sym("i64"), [sym("val->i64"), sym("msg")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("mw"), 7], 5], [sym("ret"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("-"), sym("mw"), 5]],
                        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]],
                        [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 255]],
                        [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("and"), [sym("!="), sym("sub"), 136], [sym("!="), sym("sub"), 56]],
                            [sym("u<"), sym("totb"), 65536],
                            [sym("u>"), sym("totb"), 268435472],
                            [
                                sym("!="),
                                sym("totb"),
                                [sym("+"), 16, [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8], 3]]
                            ]
                        ],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                            [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                            [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("not"),
                                [
                                    sym("or"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("ns"), 0],
                                        [sym("u>="), sym("obj"), sym("ns")],
                                        [sym("u<="), [sym("+"), sym("obj"), sym("totb")], sym("ne")]
                                    ],
                                    [
                                        sym("and"),
                                        [sym("!="), sym("os"), 0],
                                        [sym("u>="), sym("obj"), sym("os")],
                                        [sym("u<="), [sym("+"), sym("obj"), sym("totb")], sym("ob")]
                                    ]
                                ]
                            ],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("a"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("arch-id")], 1],
                                    [sym("and"), [sym("+"), sym("obj"), 16399], -16384],
                                    [sym("and"), [sym("+"), sym("obj"), 4111], -4096]
                                ]
                            ],
                            [
                                sym("b"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("arch-id")], 1],
                                    [sym("and"), [sym("+"), sym("obj"), sym("totb")], -16384],
                                    [sym("and"), [sym("+"), sym("obj"), sym("totb")], -4096]
                                ]
                            ],
                            [sym("len"), sym("i64"), [sym("-"), sym("b"), sym("a")]],
                            [sym("h"), sym("i64"), [sym("-"), sym("a"), sym("obj")]],
                            [sym("tl"), sym("i64"), [sym("-"), [sym("+"), sym("obj"), sym("totb")], sym("b")]],
                            [
                                sym("tok"),
                                sym("i64"),
                                [sym("call"), "rt_w2p_msg_alloc", [sym("+"), 40, [sym("+"), sym("h"), sym("tl")]]]
                            ],
                            [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                            [
                                sym("pinned"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("os"), 0],
                                        [sym("u>="), sym("obj"), sym("os")],
                                        [sym("u<="), [sym("+"), sym("obj"), sym("totb")], [sym("tc-load"), sym("old-bump")]],
                                        [sym("=="), [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1], 0]
                                    ],
                                    0,
                                    1
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("tok"), 0], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [[sym("pg"), sym("i64"), -1]],
                            [
                                sym("impl"),
                                [
                                    sym("x86-64"),
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("call"), "rt_acr_mv_pin_ok", sym("pinned")], 0],
                                        [sym("set!"), sym("pg"), [sym("call"), "rt_acr_sys_mremap", sym("a"), sym("len"), sym("len"), 5, 0]]
                                    ]
                                ],
                                [sym("portable"), [sym("set!"), sym("pg"), -1]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("<="), sym("pg"), 0],
                                    [sym("u>"), sym("pg"), -4096],
                                    [sym("!="), [sym("and"), sym("pg"), 4095], 0]
                                ],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("pg"), [sym("sys"), sym("mmap"), 0, sym("len"), 3, 34, -1, 0]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("pg"), 0], [sym("u>"), sym("pg"), -4096]],
                                        [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("tok")], [sym("ret"), 0]]
                                    ],
                                    [sym("memcpy"), [sym("i64->ptr"), sym("pg")], [sym("i64->ptr"), sym("a")], sym("len")],
                                    [sym("call-void"), "rt_acr_madvise_inward", sym("a"), sym("b")]
                                ]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("tok"), 64]],
                                [sym("i64->ptr"), sym("obj")],
                                sym("h")
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tok"), 64], sym("h")]],
                                [sym("i64->ptr"), sym("b")],
                                sym("tl")
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0, [sym("or"), 4096, sym("sub")]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8, 0],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("obj")],
                                16,
                                [sym("or"), [sym("shl"), [sym("-"), sym("totb"), 16], 8], 16]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 16, [sym("shl"), 1, 57]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 24, sym("pg")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 32, sym("len")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 40, sym("h")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 48, sym("tl")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tok")], 56, sym("totb")],
                            [sym("ret"), sym("tok")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_mv_drop",
            [[sym("m"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("pg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 24]]],
                [
                    sym("if"),
                    [sym("!="), sym("pg"), 0],
                    [
                        sym("sys-void"),
                        sym("munmap"),
                        sym("pg"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 32]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_w2p_msg_free", sym("m")]
        ],
        [
            sym("routine"),
            "rt_acr_mv_pin_ok",
            [[sym("pinned"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("pinned"), 0], [sym("ret"), 1]],
            [
                sym("if"),
                [
                    sym("<="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_mv_pin_budget"]], 0],
                    0
                ],
                [sym("ret"), 0]
            ],
            [
                sym("ret"),
                [
                    sym("if"),
                    [
                        sym(">"),
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_mv_pin_budget"]], 0, -1],
                        0
                    ],
                    1,
                    0
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_mv_old_bump",
            [[sym("sz0"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("u>"), sym("sz0"), 536870912], [sym("ret"), 0]],
            [
                sym("let*"),
                [
                    [
                        sym("sz"),
                        sym("i64"),
                        [sym("if"), [sym("<="), sym("sz0"), 0], 8, [sym("and"), [sym("+"), sym("sz0"), 7], -8]]
                    ],
                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("os"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                            [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("alt_s"), 1], 0],
                            [sym("call-void"), "rt_w1s_ring_leave", 0, 0],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("alt_s"), 0], [sym("u>"), sym("alt_e"), sym("alt_s")]],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
                                    [sym("tc-store"), sym("old-alt-start"), 0],
                                    [sym("tc-store"), sym("old-alt-end"), 0]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                                [sym("base_sz"), sym("i64"), [sym("if"), [sym("u>"), sym("nsz"), 1048576], sym("nsz"), 1048576]],
                                [sym("need_sz"), sym("i64"), [sym("and"), [sym("+"), sym("sz"), 4095], -4096]],
                                [
                                    sym("isz"),
                                    sym("i64"),
                                    [sym("if"), [sym("u<"), sym("base_sz"), sym("need_sz")], sym("need_sz"), sym("base_sz")]
                                ]
                            ],
                            [sym("if"), [sym("=="), [sym("call"), "rt_w1s_old_try_init", sym("isz")], 0], [sym("ret"), 0]]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
                        [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), [sym("+"), sym("ob"), sym("sz")], sym("oe")],
                        [
                            sym("let*"),
                            [
                                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                [sym("os1"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                                [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                                [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                                [
                                    sym("used_n"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("ns"), 0], [sym("u>="), sym("cur_hp"), sym("ns")]],
                                        [sym("-"), sym("cur_hp"), sym("ns")],
                                        0
                                    ]
                                ],
                                [
                                    sym("old_used"),
                                    sym("i64"),
                                    [sym("if"), [sym("u>="), sym("ob"), sym("os1")], [sym("-"), sym("ob"), sym("os1")], 0]
                                ],
                                [
                                    sym("need0"),
                                    sym("i64"),
                                    [sym("+"), [sym("+"), [sym("+"), sym("old_used"), sym("used_n")], sym("sz")], 4096]
                                ],
                                [sym("min_sz"), sym("i64"), [sym("and"), [sym("+"), sym("need0"), 4095], -4096]]
                            ],
                            [sym("if"), [sym("u>"), sym("min_sz"), 4294967296], [sym("ret"), 0]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1], 0],
                                    [sym("u>"), sym("min_sz"), 1073741824]
                                ],
                                [
                                    sym("let"),
                                    [[sym("pm"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("min_sz"), 3, 34, -1, 0]]],
                                    [sym("if"), [sym("or"), [sym("<="), sym("pm"), 0], [sym("u>"), sym("pm"), -4096]], [sym("ret"), 0]],
                                    [sym("sys-void"), sym("munmap"), sym("pm"), sym("min_sz")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 2],
                                [
                                    sym("let"),
                                    [
                                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                                        [
                                            sym("sbhp"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("u>"), sym("cur_hp"), sym("sbhp")],
                                        [
                                            sym("let"),
                                            [
                                                [sym("used"), sym("i64"), [sym("-"), sym("cur_hp"), sym("sbhp")]],
                                                [
                                                    sym("mlft"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("u>"), sym("used"), sym("mlft")],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, 0],
                                                    [sym("ret"), 0]
                                                ]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("tc"), 336]],
                                                0,
                                                [sym("-"), sym("mlft"), sym("used")]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("cur_hp")]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("orig_hl"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0]
                                            ]
                                        ],
                                        [sym("if"), [sym("!="), sym("orig_hl"), 0], [sym("hl-set"), sym("orig_hl")]]
                                    ]
                                ]
                            ],
                            [sym("tc-store"), sym("is-major"), sym("sz")],
                            [sym("call-void"), "rt_gc_entry"],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 2],
                                [
                                    sym("let*"),
                                    [
                                        [sym("nhp"), sym("i64"), [sym("hp-get")]],
                                        [sym("nhl"), sym("i64"), [sym("hl-get")]],
                                        [
                                            sym("mlft2"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                        ],
                                        [
                                            sym("avail2"),
                                            sym("i64"),
                                            [sym("if"), [sym("u>="), sym("nhl"), sym("nhp")], [sym("-"), sym("nhl"), sym("nhp")], 0]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0, sym("nhl")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("nhp")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("nhp")],
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("mlft2"), sym("avail2")],
                                        [sym("hl-set"), [sym("+"), sym("nhp"), sym("mlft2")]]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("ob"), [sym("tc-load"), sym("old-bump")]],
                            [sym("set!"), sym("oe"), [sym("tc-load"), sym("old-end")]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("tc-load"), sym("old-start")], 0],
                                    [sym("u>"), [sym("+"), sym("ob"), sym("sz")], sym("oe")]
                                ],
                                [sym("ret"), 0]
                            ]
                        ]
                    ],
                    [sym("tc-store"), sym("old-bump"), [sym("+"), sym("ob"), sym("sz")]],
                    [
                        sym("tc-store"),
                        sym("gc-bytes-alloc"),
                        [sym("+"), [sym("tc-load"), sym("gc-bytes-alloc")], sym("sz")]
                    ],
                    [sym("ret"), sym("ob")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_mv_adopt",
            [[sym("m"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("pg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 24]],
                    [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 32]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 40]],
                    [sym("tl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 48]],
                    [sym("totb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 56]],
                    [
                        sym("al"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("u>="), sym("totb"), 4194304],
                            2097152,
                            [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096]
                        ]
                    ],
                    [sym("sz"), sym("i64"), [sym("+"), sym("totb"), sym("al")]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, sym("pg")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, sym("len")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504]], 0, sym("m")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 65512]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 8]
                ],
                [
                    sym("let"),
                    [[sym("p"), sym("i64"), [sym("call"), "rt_acr_mv_old_bump", sym("sz")]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512]], 0, 0],
                    [
                        sym("if"),
                        [sym("=="), sym("p"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_mv_drop", sym("m")],
                            [sym("call-void"), "rt_gc_oom"],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("q2"),
                                sym("i64"),
                                [
                                    sym("+"),
                                    sym("p"),
                                    [sym("and"), [sym("-"), [sym("-"), sym("pg"), sym("h")], sym("p")], [sym("-"), sym("al"), 1]]
                                ]
                            ],
                            [sym("dst"), sym("i64"), [sym("+"), sym("q2"), sym("h")]],
                            [sym("gap"), sym("i64"), [sym("-"), sym("q2"), sym("p")]],
                            [
                                sym("tail"),
                                sym("i64"),
                                [sym("-"), [sym("+"), sym("p"), sym("sz")], [sym("+"), sym("q2"), sym("totb")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("gap"), 0],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("p")],
                                0,
                                [sym("or"), [sym("shl"), sym("gap"), 8], 16]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("tail"), 0],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("q2"), sym("totb")]],
                                0,
                                [sym("or"), [sym("shl"), sym("tail"), 8], 16]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [
                                            sym("=="),
                                            [sym("call"), "rt_acr_mv_pin_ok", [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1]],
                                            0
                                        ],
                                        -22,
                                        [sym("call"), "rt_acr_sys_mremap", sym("pg"), sym("len"), sym("len"), 3, sym("dst")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("rc"), sym("dst")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 24, 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("rc"), -22],
                                            [sym("!="), sym("rc"), -1],
                                            [sym("!="), sym("rc"), -38],
                                            [sym("!="), sym("rc"), -13]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("rr"), sym("i64"), [sym("sys"), sym("mmap"), sym("dst"), sym("len"), 3, 1048610, -1, 0]]],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("rr"), sym("dst")],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("if"),
                                                        [sym("and"), [sym(">"), sym("rr"), 0], [sym("u<="), sym("rr"), -4096]],
                                                        [sym("sys-void"), sym("munmap"), sym("rr"), sym("len")]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1], 0],
                                                        [
                                                            sym("call-void"),
                                                            "rt_w1s_ring_leave",
                                                            [sym("tc-load"), sym("old-start")],
                                                            [sym("tc-load"), sym("old-end")]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_acr_mv_drop", sym("m")],
                                                    [
                                                        sym("if"),
                                                        [sym("or"), [sym("=="), sym("rc"), -12], [sym("=="), sym("rr"), -12]],
                                                        [sym("call-void"), "rt_gc_oom"],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_mv_remap"]]
                                                    ],
                                                    [sym("ret"), [None]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("pg")], sym("len")]
                                ]
                            ]
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("q2")], [sym("i64->ptr"), [sym("+"), sym("m"), 64]], sym("h")],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("dst"), sym("len")]],
                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 64], sym("h")]],
                            sym("tl")
                        ],
                        [sym("call-void"), "rt_acr_mv_drop", sym("m")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("q2"), 5]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_send_move",
            [[sym("pid"), sym("val")], [sym("msg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), [sym("val->i64"), sym("pid")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wp"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 0], 248],
                            72
                        ]
                    ],
                    [sym("tailcall"), "rt_acr_send", sym("pid"), sym("msg")]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("raw_pid"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 8]
                        ],
                        [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32]],
                        [
                            sym("my_node"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0]],
                        [sym("tailcall"), "rt_acr_send", sym("pid"), sym("msg")]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_w2p_enter_multicore"]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]], 122888], 0],
                        [sym("call"), "rt_acr_current_actor"]
                    ],
                    [
                        sym("let"),
                        [[sym("tok"), sym("i64"), [sym("call"), "rt_acr_mv_detach", sym("msg")]]],
                        [sym("if"), [sym("=="), sym("tok"), 0], [sym("tailcall"), "rt_acr_send", sym("pid"), sym("msg")]],
                        [
                            sym("let*"),
                            [
                                [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295]],
                                [sym("is_main"), sym("b1"), [sym("=="), sym("dst_local"), 1]],
                                [
                                    sym("act"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        sym("is_main"),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_main_act"]], 0],
                                        [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]
                                    ]
                                ],
                                [sym("dres"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("act"), 0],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("dres"), [sym("call"), "rt_acr_deliver_msg", sym("act"), sym("tok"), 0]],
                                    [sym("if"), [sym("not"), sym("is_main")], [sym("call-void"), "rt_acr_desc_release", sym("act")]]
                                ]
                            ],
                            [sym("if"), [sym("<="), sym("dres"), 0], [sym("call-void"), "rt_acr_mv_drop", sym("tok")]],
                            [
                                sym("if"),
                                [sym("=="), sym("dres"), -2],
                                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("dres"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_mbox_full"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("ret"), sym("msg")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_recv_vec_kind",
            [[sym("ms"), sym("val")], [sym("sub"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wm"), sym("i64"), [sym("val->i64"), sym("ms")]], [sym("v"), sym("val"), [None]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wm"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("wm"), 0],
                    [sym("set!"), sym("v"), [sym("call"), "rt_acr_recv"]],
                    [
                        sym("let"),
                        [[sym("r"), sym("val"), [sym("call"), "rt_acr_recv_timeout", sym("ms")]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("val->i64"), sym("r")], 7],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_mv_timeout"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("v"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("r")], 1]], 16]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("vw"), sym("i64"), [sym("val->i64"), sym("v")]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("vw"), 7], 5],
                            [
                                sym("!="),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("vw"), 5]], 0], 255],
                                sym("sub")
                            ]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_mv_kind"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [sym("ret"), sym("v")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_recv_i64_vec",
            [[sym("ms"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_acr_recv_vec_kind", sym("ms"), 136]
        ],
        [
            sym("routine"),
            "rt_acr_recv_f64_vec",
            [[sym("ms"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_acr_recv_vec_kind", sym("ms"), 56]
        ],
        [
            sym("routine"),
            "rt_acr_recv_slow",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let-mv"),
                [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
                [sym("call"), "rt_acr_recv_mbox_impl", -1],
                [sym("ret"), sym("mv")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_recv",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("st")], 7], 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("hd"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1]], 8]
                            ],
                            [
                                sym("tl"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1]], 16]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), [sym("val->i64"), sym("hd")], 7], 1],
                            [sym("tailcall"), "rt_w2p_err_type_val"]
                        ],
                        [sym("tc-store"), sym("root-stash"), sym("tl")],
                        [
                            sym("ret"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hd")], 1]], 8]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("act"), 0],
                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("let"),
                            [
                                [
                                    sym("hw"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122960]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("hw"), 0],
                                [
                                    sym("let"),
                                    [[sym("word"), sym("i64"), [sym("xor"), sym("hw"), 3]]],
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122960]], 0, 0],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), sym("word"), 7], 0],
                                        [sym("ret"), [sym("i64->val"), sym("word")]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), sym("word"), 7], 2],
                                        [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")]]
                                    ],
                                    [
                                        sym("ret"),
                                        [sym("if"), [sym("=="), sym("word"), 6], [sym("true")], [sym("i64->val"), sym("word")]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 232], 0],
                                [
                                    sym("<="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_attached"]], 0],
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tc_cache"]], 0]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]]],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 1], 0],
                                    [sym("call-void"), "rt_spin_lock", sym("mlk")]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2],
                                    [
                                        sym("progn"),
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0],
                                        [sym("tailcall"), "rt_acr_recv_slow"]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("iw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 200]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("iw"), 0],
                                        [
                                            sym("let"),
                                            [[sym("word"), sym("i64"), [sym("xor"), sym("iw"), 3]]],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 200, 0],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("act")],
                                                168,
                                                [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 168], 1]
                                            ],
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("and"), sym("word"), 7], 0],
                                                [sym("ret"), [sym("i64->val"), sym("word")]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("and"), sym("word"), 7], 2],
                                                [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word")]]
                                            ],
                                            [
                                                sym("ret"),
                                                [sym("if"), [sym("=="), sym("word"), 6], [sym("true")], [sym("i64->val"), sym("word")]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 72], 0],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("w"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122896]], 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("w"), 0],
                                                [sym("<"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120], 64],
                                                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("w")], 80], 0]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("next"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("w")], 80, 0]]],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("next"), 0],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [sym("nsp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 24]],
                                                            [sym("ntc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("next")], 32]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("and"), [sym("!="), sym("nsp"), 0], [sym("!="), sym("ntc"), 0]],
                                                            [
                                                                sym("let"),
                                                                [[sym("streak"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 120]]],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122896]], 0, sym("w")],
                                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 4],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("next")], 16, 1],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122912]], 0, 0],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122928]], 0, 0],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("next")], 192], 2],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ntc"), 122880]], 0, 0]
                                                                ],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 88, sym("next")],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 96, sym("act")],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w")], 120, [sym("+"), sym("streak"), 1]],
                                                                [sym("call-void"), "rt_acr_ctx_switch", [sym("+"), sym("act"), 24], sym("nsp"), sym("ntc")],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("tc2"), sym("i64"), [sym("tc-load"), sym("base")]],
                                                                        [
                                                                            sym("w2"),
                                                                            sym("i64"),
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 122896]], 0]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("!="), sym("w2"), 0],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w2")], 96]]],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), sym("prev"), 0],
                                                                                [
                                                                                    sym("progn"),
                                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("w2")], 96, 0],
                                                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 64, 0]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("hw2"),
                                                                                    sym("i64"),
                                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 122960]], 0]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), sym("hw2"), 0],
                                                                                [
                                                                                    sym("let"),
                                                                                    [[sym("word2"), sym("i64"), [sym("xor"), sym("hw2"), 3]]],
                                                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 122960]], 0, 0],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("=="), [sym("and"), sym("word2"), 7], 0],
                                                                                        [sym("ret"), [sym("i64->val"), sym("word2")]]
                                                                                    ],
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("=="), [sym("and"), sym("word2"), 7], 2],
                                                                                        [sym("ret"), [sym("call"), "rt_acr_decode_local_down", sym("word2")]]
                                                                                    ],
                                                                                    [
                                                                                        sym("ret"),
                                                                                        [sym("if"), [sym("=="), sym("word2"), 6], [sym("true")], [sym("i64->val"), sym("word2")]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_acr_recv_slow"]
                                                            ],
                                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("w")], 80, sym("next")]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("mlk")], 0, 0]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_acr_recv_slow"]
        ],
        [
            sym("routine"),
            "rt_acr_recv_timeout",
            [[sym("ms"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wm"), sym("i64"), [sym("val->i64"), sym("ms")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wm"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), [sym("val->i64"), sym("st")], 7], 1],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("env"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1]], 8]
                                ],
                                [
                                    sym("tl"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1]], 16]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), [sym("val->i64"), sym("env")], 7], 1],
                                [sym("tailcall"), "rt_w2p_err_type_val"]
                            ],
                            [sym("tc-store"), sym("root-stash"), sym("tl")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("hd"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("env")], 1]], 8]
                                    ],
                                    [sym("ok_s"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_ok"]]]
                                ],
                                [sym("ret"), [sym("call"), "rt_b_cons", sym("ok_s"), sym("hd")]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("m"), sym("i64"), [sym("sar"), sym("wm"), 3]],
                        [sym("mc"), sym("i64"), [sym("if"), [sym(">"), sym("m"), 4611686018427], 4611686018427, sym("m")]],
                        [sym("dl"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("m"), 0],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122888]], 0],
                                0
                            ],
                            [sym("set!"), sym("dl"), [sym("-"), -2, [sym("*"), sym("mc"), 1000000]]],
                            [
                                sym("let-mv"),
                                [[sym("mv0"), sym("val")], [sym("ok0"), sym("i64")]],
                                [sym("call"), "rt_acr_recv_mbox_impl", 0],
                                [sym("if"), [sym("!="), sym("ok0"), 0], [sym("tailcall"), "rt_acr_ok_cons", sym("mv0")]],
                                [
                                    sym("let"),
                                    [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                    [
                                        sym("if"),
                                        [sym(">="), sym("now"), 0],
                                        [
                                            sym("set!"),
                                            sym("dl"),
                                            [sym("call"), "rt_acr_dl_after", sym("now"), [sym("*"), sym("mc"), 1000000]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
                        [sym("call"), "rt_acr_recv_mbox_impl", sym("dl")],
                        [sym("if"), [sym("=="), sym("ok"), 0], [sym("ret"), [None]]],
                        [sym("tailcall"), "rt_acr_ok_cons", sym("mv")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_ok_cons",
            [[sym("msg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("msg_keep"), sym("val"), sym("msg")],
                    [
                        sym("ok_w"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sym_ok"]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ok_w"), 0],
                    [
                        sym("progn"),
                        [
                            sym("set!"),
                            sym("ok_w"),
                            [sym("val->i64"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_ok"]]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("ok_w"), 7], 3],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_sym_ok"]], 0, sym("ok_w")]
                        ]
                    ]
                ],
                [sym("ret"), [sym("call"), "rt_b_cons", [sym("i64->val"), sym("ok_w")], sym("msg_keep")]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_recv_mbox_raw",
            [[sym("dl"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wd"), sym("i64"), [sym("val->i64"), sym("dl")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wd"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
                    [
                        sym("call"),
                        "rt_acr_recv_mbox_impl",
                        [sym("if"), [sym("<"), sym("wd"), 0], -1, [sym("sar"), sym("wd"), 3]]
                    ],
                    [sym("if"), [sym("=="), sym("ok"), 0], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [
                            [sym("mv_keep"), sym("val"), sym("mv")],
                            [sym("ok_s"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_ok"]]]
                        ],
                        [sym("ret"), [sym("call"), "rt_b_cons", sym("ok_s"), sym("mv_keep")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_monitor",
            [[sym("pid"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), [sym("val->i64"), sym("pid")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wp"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 0], 248],
                            72
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                        0
                    ],
                    [sym("call-void"), "rt_w2p_enter_multicore"]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [
                            sym("self_act0"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122888]], 0]
                        ],
                        [
                            sym("self_act"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("!="), sym("self_act0"), 0],
                                sym("self_act0"),
                                [sym("call"), "rt_acr_current_actor"]
                            ]
                        ],
                        [
                            sym("raw_pid"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pid")], 5]], 8]
                        ],
                        [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32]],
                        [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295]],
                        [
                            sym("my_node"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("dst_node"), sym("my_node")], [sym("=="), sym("dst_node"), 0]],
                        [
                            sym("progn"),
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("cur_w"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 122896]], 0]
                                    ],
                                    [
                                        sym("cached"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("!="), sym("cur_w"), 0],
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 104],
                                            0
                                        ]
                                    ],
                                    [
                                        sym("cache_hit"),
                                        sym("b1"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("cached"), 0],
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_w")], 112], sym("dst_local")],
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cached")], 88], 0]
                                        ]
                                    ],
                                    [
                                        sym("target"),
                                        sym("i64"),
                                        [sym("if"), sym("cache_hit"), sym("cached"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("target"), 0],
                                    [
                                        sym("let"),
                                        [
                                            [sym("mlk"), sym("i64"), [sym("+"), sym("target"), 64]],
                                            [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 0]],
                                            [sym("spill"), sym("i64"), 0]
                                        ],
                                        [sym("call-void"), "rt_spin_lock", sym("mlk")],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88], 0],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("target")], 240], 0],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 240, sym("wid")],
                                                    [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                                    [
                                                        sym("if"),
                                                        [sym("not"), sym("cache_hit")],
                                                        [sym("call-void"), "rt_acr_desc_release", sym("target")]
                                                    ],
                                                    [sym("ret"), [sym("true")]]
                                                ],
                                                [sym("set!"), sym("spill"), 1]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("spill"), 0],
                                            [
                                                sym("let"),
                                                [[sym("mn"), sym("i64"), [sym("call"), "rt_w2p_mon_alloc"]]],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("mn"), 0],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("if"),
                                                            [sym("not"), sym("cache_hit")],
                                                            [sym("call-void"), "rt_acr_desc_release", sym("target")]
                                                        ],
                                                        [sym("call-void"), "rt_gc_oom"],
                                                        [sym("ret"), [None]]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88], 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mn")], 0, sym("wid")],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), sym("mn")],
                                                            8,
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("target")], 96]
                                                        ],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 96, sym("mn")],
                                                        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                                        [
                                                            sym("if"),
                                                            [sym("not"), sym("cache_hit")],
                                                            [sym("call-void"), "rt_acr_desc_release", sym("target")]
                                                        ],
                                                        [sym("ret"), [sym("true")]]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                                [sym("call-void"), "rt_w2p_mon_free", sym("mn")]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("not"), sym("cache_hit")],
                                            [sym("call-void"), "rt_acr_desc_release", sym("target")]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("pid_keep"), sym("val"), sym("pid")],
                                    [sym("np"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_noproc"]]],
                                    [sym("dn"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_down"]]],
                                    [sym("tail1"), sym("val"), [sym("call"), "rt_b_cons", sym("np"), [None]]],
                                    [sym("tail2"), sym("val"), [sym("call"), "rt_b_cons", sym("pid_keep"), sym("tail1")]],
                                    [sym("msg_val"), sym("val"), [sym("call"), "rt_b_cons", sym("dn"), sym("tail2")]],
                                    [sym("enc"), sym("i64"), [sym("call"), "rt_wire_encode", sym("msg_val"), 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<="), [sym("call"), "rt_acr_deliver_msg", sym("self_act"), sym("enc"), 0], 0],
                                    [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                ],
                                [sym("ret"), [sym("true")]]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("my_lid"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 0], 4294967295]
                            ],
                            [
                                sym("ref"),
                                sym("i64"),
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rmon_next_ref"]], 0, 1]
                            ],
                            [sym("peer"), sym("i64"), [sym("call"), "rt_w2p_peer_lookup", sym("dst_node")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("peer"), 0],
                                [sym("<"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8], 0]
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_deliver_rmon_down", sym("self_act"), sym("ref"), sym("raw_pid"), 3],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("ref"), 3]]]
                            ]
                        ],
                        [sym("call-void"), "rt_acr_reactor_ensure"],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_acr_node_send_mon_req",
                                        sym("raw_pid"),
                                        sym("dst_node"),
                                        sym("peer"),
                                        sym("my_node"),
                                        sym("my_lid"),
                                        sym("ref")
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("rc"), 0],
                                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("rc"), 0],
                                [sym("call-void"), "rt_acr_deliver_rmon_down", sym("self_act"), sym("ref"), sym("raw_pid"), 3]
                            ]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("ref"), 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_lib_shutdown",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("if"),
                [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_inited"]], 0], 0],
                [sym("ret"), -1]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_reactor_inited"]], 0],
                    0
                ],
                [sym("ret"), -1]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_ctrl_inited"]], 0],
                    0
                ],
                [sym("ret"), -1]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_inited"]], 0],
                    0
                ],
                [sym("ret"), -1]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_inited"]], 0],
                    0
                ],
                [sym("ret"), -1]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_node_listen_claimed"]], 0],
                    0
                ],
                [sym("ret"), -1]
            ],
            [
                sym("let"),
                [[sym("bk"), sym("i64"), [sym("sym-addr"), "rt_peer_buckets"]], [sym("b"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("b"), 256],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [
                                sym("load-acq"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("bk"), [sym("shl"), sym("b"), 3]]],
                                0
                            ],
                            0
                        ],
                        [sym("ret"), -1]
                    ],
                    [sym("set!"), sym("b"), [sym("+"), sym("b"), 1]]
                ]
            ],
            [sym("tailcall"), "rt_lib_shutdown"]
        ]
    ]

# Return the complete list of trusted Alien-S v2 (data ...) and (routine ...) forms for the ACR runtime.
def xa_acr_rt_forms():
    return xa_acr_rt_concat([
        xa_acr_rt_data_forms(),
        xa_acr_links_data_forms(),
        xa_acr_rt_core_routines(),
        xa_acr_rt_sched_routines(),
        xa_acr_rt_abi_routines(),
        xa_acr_links_routines()
    ])

# Return the exact signature allowlist matching every (routine ...) in xa-acr-rt-forms.
def xa_acr_rt_expected_sigs():
    return xa_append_fast(
        [
            ["rt_acr_parse_env_u64", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_parse_sim_seed", None, ["i64"]],
            ["rt_acr_sim_rand", None, ["i64"]],
            ["rt_acr_scrub_qwords", ["i64", "i64"], None],
            ["rt_acr_scrub_tc", ["i64"], None],
            ["rt_acr_tc_ffi_release", ["i64"], None],
            ["rt_acr_slab_cold_push_locked", ["i64"], None],
            ["rt_acr_slab_cold_pop_locked", None, ["i64"]],
            ["rt_acr_alloc_actor_region", None, ["i64", "i64", "i64", "i64"]],
            ["rt_acr_free_actor_region", ["i64", "i64", "i64", "i64", "i64"], None],
            ["rt_acr_slab_warm_add_locked", ["i64"], None],
            ["rt_acr_slab_detach_excess", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_slab_reclaim_yield", ["i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_slab_reclaim_idle", ["i64", "i64", "i64"], None],
            ["rt_acr_tc_get", None, ["i64"]],
            ["rt_acr_tc_alloc", None, ["i64"]],
            ["rt_acr_madvise_pages", ["i64", "i64", "i64"], None],
            ["rt_acr_madvise_inward", ["i64", "i64"], None],
            ["rt_acr_tc_drop_cold_pages", ["i64"], None],
            ["rt_acr_tc_put", ["i64"], None],
            ["rt_acr_tc_fresh", None, ["i64"]],
            ["rt_acr_fn_needs_tc", ["val"], ["i64"]],
            ["rt_acr_tc_clean", ["i64"], ["i64"]],
            ["rt_acr_tc_snapshot", ["i64", "i64", "i64"], None],
            ["rt_acr_cblk_alloc", ["i64"], ["i64"]],
            ["rt_acr_cblk_shrink", ["i64", "i64"], None],
            ["rt_acr_cblk_free", ["i64"], None],
            ["rt_acr_nz_range", ["i64", "i64"], ["i64"]],
            ["rt_acr_snap_nnz", ["i64"], ["i64"]],
            ["rt_acr_spk_pack", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_spk_unpack", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_snap_sparse", ["i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_stk_detach", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_snap_word", ["i64", "i64"], ["i64"]],
            ["rt_acr_stk_drop", ["i64"], None],
            ["rt_acr_stk_attach", ["i64"], ["i64"]],
            ["rt_acr_glob_pop", ["i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_sarg_try_inline", ["val"], ["i64", "i64", "i64"]],
            ["rt_acr_sarg_compact", ["i64"], ["i64"]],
            ["rt_acr_sarg_free", ["i64"], None],
            ["rt_acr_mag_slot", ["i64"], ["i64"]],
            ["rt_acr_mag_pop", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_mag_push", ["i64", "i64", "i64", "i64", "i64", "i64"], None],
            ["rt_acr_desc_alloc", None, ["i64"]],
            ["rt_acr_desc_recycle", ["i64"], None],
            ["rt_acr_tbl_ensure", None, ["i64"]],
            ["rt_acr_tbl_insert", ["i64"], None],
            ["rt_acr_tbl_lookup", ["i64"], ["i64"]],
            ["rt_acr_tbl_unlink", ["i64"], None],
            ["rt_acr_theap_up", ["i64", "i64", "i64", "i64"], None],
            ["rt_acr_theap_down", ["i64", "i64", "i64", "i64"], None],
            ["rt_acr_theap_delete", ["i64", "i64"], None],
            ["rt_acr_timer_insert_locked", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_timer_update_locked", ["i64", "i64", "i64"], None],
            ["rt_acr_timer_remove_locked", ["i64", "i64"], None],
            ["rt_acr_runq_push_locked", ["i64", "i64"], None],
            ["rt_acr_runq_dec_locked", ["i64", "i64"], None],
            ["rt_acr_pop_ready", ["i64"], ["i64"]],
            ["rt_acr_wake_sleeping_peer", ["i64"], None],
            ["rt_acr_wake_sleeping_peer_io", ["i64"], None],
            ["rt_acr_signal_sleeping_peer", ["i64"], None],
            ["rt_acr_peer_runnext_locked", ["i64"], ["i64"]],
            ["rt_acr_rn_tag", ["i64"], ["i64"]],
            ["rt_acr_try_steal", ["i64"], ["i64"]],
            ["rt_acr_no_thp_main", None, None],
            ["rt_acr_ensure_main", None, ["i64"]],
            ["rt_acr_current_actor", None, ["i64"]],
            ["rt_acr_claim_worker_wake_ex", ["i64"], ["i64"]],
            ["rt_acr_claim_worker_wake", ["i64"], ["i64"]],
            ["rt_acr_reactor_shard_has_waiters", ["i64"], ["i64"]],
            ["rt_acr_reactor_kick_worker", ["i64"], None],
            ["rt_acr_signal_worker", ["i64", "i64"], None],
            ["rt_acr_wake_local_io", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_wake_batch_on_worker", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_pool_pop", ["i64", "i64"], ["i64", "i64", "i64", "i64"]],
            ["rt_acr_init_tc", ["i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_deliver_msg", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_finish_handoff", None, None],
            ["rt_acr_try_recv_handoff", ["i64"], ["i64"]],
            ["rt_acr_decode_local_down", ["i64"], ["val"]],
            ["rt_acr_deliver_local_down", ["i64", "i64", "i64", "i64"], None],
            ["rt_acr_reap_actor", ["i64", "i64", "i64"], None],
            ["rt_acr_slot_oom", ["i64", "i64"], None],
            ["rt_acr_worker_entry", ["i64"], None],
            ["rt_acr_sim_release", None, None],
            ["rt_acr_park_wait_io", ["i64"], None],
            ["rt_acr_wake_from_io", ["i64"], None],
            ["rt_acr_probe_fsgsbase", None, ["i64"]],
            ["rt_acr_probe_pagesz", None, ["i64"]],
            ["rt_acr_ensure_sched", None, None],
            ["rt_acr_reclaim_heap_keep_rb", ["i64"], None],
            ["rt_acr_actor_catch", ["val"], None],
            ["rt_acr_apply_list_entry", None, ["val"]],
            ["rt_acr_actor_entry", None, None],
            ["rt_acr_actor_finish", ["i64"], None],
            ["rt_acr_poll_slow", None, None],
            ["rt_acr_park_evac", None, None],
            ["rt_acr_park_restore", None, None],
            ["rt_acr_clock_now", ["i64"], ["i64"]],
            ["rt_acr_dl_after", ["i64", "i64"], ["i64"]],
            ["rt_acr_park_timer_locked", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_park_key", ["i64"], ["i64"]],
            ["rt_acr_arm_pending_locked", ["i64", "i64", "i64", "i64"], ["i64", "i64"]],
            ["rt_acr_recv_mbox_impl", ["i64"], ["val", "i64"]],
            ["rt_acr_self", None, ["val"]],
            ["rt_acr_spawn", ["val", "val"], ["val"]],
            ["rt_acr_send", ["val", "val"], ["val"]],
            ["rt_acr_mv_detach", ["val"], ["i64"]],
            ["rt_acr_mv_drop", ["i64"], None],
            ["rt_acr_mv_pin_ok", ["i64"], ["i64"]],
            ["rt_acr_mv_old_bump", ["i64"], ["i64"]],
            ["rt_acr_mv_adopt", ["i64"], ["val"]],
            ["rt_acr_send_move", ["val", "val"], ["val"]],
            ["rt_acr_recv_vec_kind", ["val", "i64"], ["val"]],
            ["rt_acr_recv_i64_vec", ["val"], ["val"]],
            ["rt_acr_recv_f64_vec", ["val"], ["val"]],
            ["rt_acr_recv_slow", None, ["val"]],
            ["rt_acr_recv", None, ["val"]],
            ["rt_acr_recv_timeout", ["val"], ["val"]],
            ["rt_acr_ok_cons", ["val"], ["val"]],
            ["rt_acr_recv_mbox_raw", ["val"], ["val"]],
            ["rt_acr_monitor", ["val"], ["val"]],
            ["rt_acr_lib_shutdown", None, ["i64"]]
        ],
        xa_acr_links_expected_sigs()
    )

# Construct the checked 9-tuple runtime manifest for the ACR M:N green-actor runtime.
def xa_acr_rt_manifest():
    return xa_acr_mk_manifest(
        "xa_acr_runtime",
        xa_acr_rt_forms(),
        xa_acr_rt_expected_sigs(),
        None,
        xa_acr_rt_asm_ir(),
        xa_acr_rt_asm_roots(),
        xa_acr_rt_data_ir(),
        xa_acr_rt_data_labels(),
        xa_acr_rt_reloc_targets()
    )

# Extend fn-lbl-map with first-class ACR builtin closure mappings (__acr_b_*).
def xa_acr_rt_bclo_fn_lbls(fn_lbl_map):
    __th_1 = fn_lbl_map
    __th_2 = xa_sb_put("__acr_b_self", ["rt_acr_self", "rt_acr_clo_self", 0], __th_1)
    __th_3 = xa_sb_put("__acr_b_spawn", ["rt_acr_spawn", "rt_acr_clo_spawn", 2], __th_2)
    __th_4 = xa_sb_put("__acr_b_send", ["rt_acr_send", "rt_acr_clo_send", 2], __th_3)
    __th_5 = xa_sb_put("__acr_b_recv", ["rt_acr_recv", "rt_acr_clo_recv", 0], __th_4)
    __th_6 = xa_sb_put("__acr_b_recv_timeout", ["rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1], __th_5)
    __th_7 = xa_sb_put("__acr_b_recv_mbox_raw", ["rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1], __th_6)
    return xa_sb_put("__acr_b_monitor", ["rt_acr_monitor", "rt_acr_clo_monitor", 1], __th_7)

# Verify ACR runtime manifest validation, bclo map entries, live Alien-S v2 lowering,
# handwritten ASM root signature checking, and stock privileged AIR verification.
def xa_acr_selftest_runtime():
    man = xa_acr_rt_manifest()
    vr = xa_acr_validate_manifest(man)
    if (not al_truthy(xa_acr_ok_p(vr))):
        raise RuntimeError(("acr-runtime-selftest: manifest validation failed: " + tail(vr)))
    else:
        vv = tail(vr)
        opt_data = nth(0, vv)
        opt_rforms = nth(1, vv)
        opt_sigs = nth(2, vv)
        bmap = xa_acr_rt_bclo_fn_lbls({})
        b_self = xa_sb_get("__acr_b_self", bmap)
        b_spawn = xa_sb_get("__acr_b_spawn", bmap)
        b_mon = xa_sb_get("__acr_b_monitor", bmap)
        if (not (al_equal(tail(b_self), ["rt_acr_self", "rt_acr_clo_self", 0]) and
            al_equal(tail(b_spawn), ["rt_acr_spawn", "rt_acr_clo_spawn", 2]) and
            al_equal(tail(b_mon), ["rt_acr_monitor", "rt_acr_clo_monitor", 1]) and
            (xa_acr_rt_stock_asm_refs() is None))):
            raise RuntimeError("acr-runtime-selftest: bclo-fn-lbls or stock-asm-refs mismatch")
        else:
            stock_raw = xa_air_rt_full_raw_and_lbl_map()
            merged_sigs = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    xa_sb_put("rt_acr_node_send_demon_async", None, __th_7)
                                                            )(xa_sb_put("rt_acr_node_send_down_async", None, __th_6))
                                                    )(xa_sb_put("rt_acr_node_send_mon_req", ["i64"], __th_5))
                                            )(xa_sb_put("rt_acr_node_send_remote", ["val"], __th_4))
                                    )(xa_sb_put("rt_acr_reactor_steal_poll_peers", None, __th_3))
                            )(xa_sb_put("rt_acr_reactor_poll_shard", None, __th_2))
                    )(xa_sb_put("rt_acr_reactor_ensure", None, __th_1))
            )(xa_acr_merge_map(opt_sigs, nth(2, stock_raw)))
            opt_fns0 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs)
            opt_fns = xa_air_l_fix_effects_opts(opt_fns0, True)
            asm_ok = xa_acr_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man))
            opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, ["privileged"])
            ver = xa_air_verify_mod_opts(opt_lmod, True)
            if (nth(0, ver) is None):
                raise RuntimeError(("acr-runtime-selftest: AIR verify failed: " + xa_be_x64_join_errs(nth(1, ver))))
            else:
                return ("acr-runtime-selftest ok (" + str(xa_list_len(opt_fns)) + " routines, " + str(xa_list_len(xa_acr_man_asm_roots(man))) + " asm roots, " + str(xa_list_len(xa_acr_man_data_labels(man))) + " data labels, AIR verified)")

