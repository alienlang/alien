// [Alien pure view (rust) | 27 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Tail-recursively reverse-prepend elements of rxs onto acc.
// local
fn xa_acr_rt_rev_prepend(rxs: Val, acc: Val) -> Val {
    if rxs.is_none() {
        acc
    } else {
        xa_acr_rt_rev_prepend(tail(rxs), cons(head(rxs), acc))
    }
}

/// Tail-recursively fold a list of form groups into a single reversed accumulator.
// local
fn xa_acr_rt_concat_rev(groups: Val, acc: Val) -> Val {
    if groups.is_none() {
        acc
    } else {
        xa_acr_rt_concat_rev(tail(groups), xa_acr_rt_rev_prepend(head(groups), acc))
    }
}

/// Flatten a list of Alien-S v2 form groups preserving declaration order.
// local
fn xa_acr_rt_concat(groups: Val) -> Val {
    reverse(xa_acr_rt_concat_rev(groups, None))
}

/// Emit forward normalized x86-64 .data IR for ACR scheduler globals, spinlocks,
/// configuration variables, and the 7 first-class ACR actor builtin closures.
pub fn xa_acr_rt_data_ir() -> Val {
    reverse(
        {
            let __th_1 = xa_asm(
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
            );
            let __th_2 = xa_rt_data_bclo("acr_apply_list_clo", "rt_acr_apply_list_entry", 0, __th_1);
            let __th_3 = xa_rt_data_bclo("rt_acr_clo_self", "rt_acr_self", 0, __th_2);
            let __th_4 = xa_rt_data_bclo("rt_acr_clo_spawn", "rt_acr_spawn", 2, __th_3);
            let __th_5 = xa_rt_data_bclo("rt_acr_clo_send", "rt_acr_send", 2, __th_4);
            let __th_6 = xa_rt_data_bclo("rt_acr_clo_recv", "rt_acr_recv", 0, __th_5);
            let __th_7 = xa_rt_data_bclo("rt_acr_clo_recv_timeout", "rt_acr_recv_timeout", 1, __th_6);
            let __th_8 = xa_rt_data_bclo("rt_acr_clo_recv_mbox_raw", "rt_acr_recv_mbox_raw", 1, __th_7);
            xa_rt_data_bclo("rt_acr_clo_monitor", "rt_acr_monitor", 1, __th_8)
        }
    )
}

/// Return the exact list of static .data labels defined by xa-acr-rt-data-ir.
pub fn xa_acr_rt_data_labels() -> Val {
    vec![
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
}

/// Return the exact quad-label relocation targets referenced by xa-acr-rt-data-ir.
pub fn xa_acr_rt_reloc_targets() -> Val {
    vec![
        "rt_acr_self",
        "rt_acr_spawn",
        "rt_acr_send",
        "rt_acr_recv",
        "rt_acr_recv_timeout",
        "rt_acr_recv_mbox_raw",
        "rt_acr_monitor",
        "rt_acr_apply_list_entry"
    ]
}

/// Subtract one reduction directly in GS-relative memory without clobbering a register.
// local
fn xa_acr_x64_decrement_reds(acc: Val) -> Val {
    xa_op1(
        "ascii",
        bytes_concat(vec![bytes_u32(746801253), bytes_byte(37), bytes_u32(122880), bytes_byte(1)]),
        acc
    )
}

/// Emit the three-instruction poll, preserving the signed <= 0 slow-path check.
pub fn xa_acr_x64_poll_ir() -> Val {
    reverse(xa_asm(None, label("rt_acr_poll"), xa_acr_x64_decrement_reds, jcc("le", "rt_acr_poll_slow"), ret()))
}

/// Subtract one reduction from the r15-pinned TC (tc-r15 x86-64 Android) without touching %gs or a register.
// local
fn xa_acr_x64_decrement_reds_r15(acc: Val) -> Val {
    xa_op1(
        "ascii",
        bytes_concat(vec![bytes_byte(73), bytes_byte(131), bytes_byte(175), bytes_u32(122880), bytes_byte(1)]),
        acc
    )
}

/// Emit the tc-r15 poll fast path (x86-64 Android), with the same signed <= 0 slow-path check.
// local
fn xa_acr_x64_poll_ir_r15() -> Val {
    reverse(
        xa_asm(
            None,
            label("rt_acr_poll"),
            xa_acr_x64_decrement_reds_r15,
            jcc("le", "rt_acr_poll_slow"),
            ret()
        )
    )
}

/// Drop a lookup/owner reference; only the last reference takes the freelist lock.
// local
fn xa_acr_x64_desc_release_ir() -> Val {
    reverse(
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
}

/// Raw Linux mremap (x86-64 syscall 25; the SysV 4th argument moves from rcx to r10) for the page-table moves of
/// linear packed-vector sends (rt_acr_mv_detach / rt_acr_mv_adopt), and madvise (28) for their copy fallback.
// local
fn xa_acr_x64_mremap_ir() -> Val {
    reverse(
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
}

/// Prepend n qword stores of rax ([rdi+off], [rdi+off+8], ...) onto the reverse x86-64 IR accumulator acc.
// local
fn xa_acr_x64_zero_qwords(off: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_acr_x64_zero_qwords(al_wrap((off + 8)), al_wrap((n - 1)), xa_op3("mov-mr", 7, off, 0, acc))
    }
}

/// Clear a retired descriptor (32 qwords) or the five control/root regions of an off-stack TC (as xa-acr-a64-clear-ir
/// does) with straight-line stores of a zeroed rax, clobbering only rax: short rep stosq runs pay microcode startup.
// local
fn xa_acr_x64_clear_ir() -> Val {
    reverse(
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
}

/// Combine the context switch, scheduler fast paths, and the off-stack reset helper.
pub fn xa_acr_rt_asm_ir() -> Val {
    xa_acr_rt_concat(vec![
        xa_acr_x64_switch_ir(),
        xa_acr_x64_trampoline_ir(),
        xa_acr_x64_init_frame_ir(),
        xa_acr_x64_poll_ir(),
        xa_acr_x64_desc_release_ir(),
        xa_acr_x64_clear_ir(),
        xa_acr_x64_mremap_ir()
    ])
}

/// Combine the tc-r15 (x86-64 Android) context switch and poll with the shared x86-64 ACR stubs: zero %gs access,
/// FSGSBASE or arch_prctl.
pub fn xa_acr_rt_asm_ir_r15() -> Val {
    xa_acr_rt_concat(vec![
        xa_acr_x64_switch_ir_r15(),
        xa_acr_x64_trampoline_ir(),
        xa_acr_x64_init_frame_ir(),
        xa_acr_x64_poll_ir_r15(),
        xa_acr_x64_desc_release_ir(),
        xa_acr_x64_clear_ir(),
        xa_acr_x64_mremap_ir()
    ])
}

/// Declare handwritten ASM root signatures checked by xa-acr-check-asm-calls.
pub fn xa_acr_rt_asm_roots() -> Val {
    vec![
        vec!["rt_acr_ctx_switch", vec!["i64", "i64", "i64"], None],
        vec!["rt_acr_ctx_init_frame", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_poll", None, None],
        vec!["rt_acr_desc_release", vec!["i64"], None],
        vec!["rt_acr_clear_tc", vec!["i64"], None],
        vec!["rt_acr_clear_desc", vec!["i64"], None],
        vec!["rt_acr_sys_mremap", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_madvise", vec!["i64", "i64", "i64"], vec!["i64"]]
    ]
}

/// Return any stock runtime routines referenced directly from handwritten ASM IR.
pub fn xa_acr_rt_stock_asm_refs() -> Val {
    None
}

/// Return static AIR (data ...) forms for ACR env keys, symbols, and diagnostics.
// local
fn xa_acr_rt_data_forms() -> Val {
    vec![
        vec![sym("data"), "acr_d_env_workers", "raw", "ALIEN_ACR_WORKERS="],
        vec![sym("data"), "acr_d_env_budget", "raw", "ALIEN_ACR_BUDGET="],
        vec![sym("data"), "acr_d_env_stack_kb", "raw", "ALIEN_ACR_STACK_KB="],
        vec![sym("data"), "acr_d_env_max_live", "raw", "ALIEN_ACR_MAX_LIVE="],
        vec![sym("data"), "acr_d_env_max_mbox", "raw", "ALIEN_ACR_MAX_MBOX="],
        vec![sym("data"), "acr_d_env_fsgsbase", "raw", "ALIEN_ACR_FSGSBASE="],
        vec![sym("data"), "acr_d_env_pool_cap", "raw", "ALIEN_ACR_POOL_CAP="],
        vec![sym("data"), "acr_d_env_work_steal", "raw", "ALIEN_ACR_WORK_STEAL="],
        vec![sym("data"), "acr_d_env_slab", "raw", "ALIEN_ACR_SLAB="],
        vec![sym("data"), "acr_d_env_guard_pages", "raw", "ALIEN_ACR_GUARD_PAGES="],
        vec![sym("data"), "acr_d_env_nursery_kb", "raw", "ALIEN_ACR_NURSERY_KB="],
        vec![sym("data"), "acr_d_env_sim_seed", "raw", "ALIEN_ACR_SIM_SEED="],
        vec![sym("data"), "acr_d_env_sim_tc_oom", "raw", "ALIEN_ACR_SIM_TC_OOM="],
        vec![sym("data"), "acr_d_env_tc_cache", "raw", "ALIEN_ACR_TC_CACHE="],
        vec![sym("data"), "acr_d_auxv_path", "raw", "/proc/self/auxv"],
        vec![
            sym("data"),
            "acr_d_down_normal",
            "raw",
            vec![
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
        vec![
            sym("data"),
            "acr_d_down_error",
            "raw",
            vec![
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
        vec![sym("data"), "acr_d_sym_ok", "string", "ok"],
        vec![sym("data"), "acr_d_sym_err", "string", "err"],
        vec![sym("data"), "acr_d_sym_down", "string", "down"],
        vec![sym("data"), "acr_d_sym_normal", "string", "normal"],
        vec![sym("data"), "acr_d_sym_error", "string", "error"],
        vec![sym("data"), "acr_d_sym_noproc", "string", "noproc"],
        vec![sym("data"), "acr_d_msg_not_pid", "string", "Expected pid\n"],
        vec![sym("data"), "acr_d_msg_sched_err", "string", "ACR scheduler initialization error\n"],
        vec![sym("data"), "acr_d_msg_spawn_err", "string", "ACR actor spawn error\n"],
        vec![sym("data"), "acr_d_msg_max_live", "string", "ACR max live actors limit exceeded\n"],
        vec![sym("data"), "acr_d_msg_cap_err", "string", "ACR actor capture copy error\n"],
        vec![sym("data"), "acr_d_msg_net_err", "string", "Remote actor send is not supported in ACR mode\n"],
        vec![
            sym("data"),
            "acr_d_msg_not_actor",
            "string",
            "Actor operation called from non-actor native thread\n"
        ],
        vec![sym("data"), "acr_d_msg_id_ovf", "string", "ACR local actor ID space exhausted\n"],
        vec![sym("data"), "acr_d_msg_mbox_full", "string", "ACR actor mailbox capacity exceeded\n"],
        vec![
            sym("data"),
            "acr_d_msg_mv_timeout",
            "string",
            "recv-i64-vec/recv-f64-vec: timed out waiting for a packed vector\n"
        ],
        vec![
            sym("data"),
            "acr_d_msg_mv_kind",
            "string",
            "recv-i64-vec/recv-f64-vec: message is not the expected packed vector\n"
        ],
        vec![
            sym("data"),
            "acr_d_msg_mv_remap",
            "string",
            "ACR linear send: heap pages could not be restored after a failed remap"
        ],
        vec![sym("data"), "acr_d_err_pfx", "string", "Error: "],
        vec![sym("data"), "acr_d_nl", "string", "\n"]
    ]
}

/// Return Alien-S v2 routines for env config parsing, the refcounted descriptor pool,
/// 65536-bucket actor hash table, runqueue helpers, and lazy main actor setup.
// local
fn xa_acr_rt_core_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_parse_env_u64",
            vec![
                vec![sym("key_ptr"), sym("i64")],
                vec![sym("key_len"), sym("i64")],
                vec![sym("def_val"), sym("i64")],
                vec![sym("min_val"), sym("i64")],
                vec![sym("max_val"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let-mv"),
                vec![vec![sym("vp"), sym("i64")], vec![sym("vl"), sym("i64")]],
                vec![sym("call"), "rt_w2p_env_get", sym("key_ptr"), sym("key_len")],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("vp"), 0], vec![sym("<="), sym("vl"), 0]],
                    vec![sym("ret"), sym("def_val")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("acc"), sym("i64"), 0], vec![sym("i"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("vl")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("vp")], sym("i")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<"), sym("c"), 48], vec![sym(">"), sym("c"), 57]],
                                vec![sym("ret"), sym("def_val")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("acc"), 900000000000000000],
                                vec![sym("set!"), sym("acc"), sym("max_val")],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("set!"),
                                        sym("acc"),
                                        vec![sym("+"), vec![sym("*"), sym("acc"), 10], vec![sym("-"), sym("c"), 48]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("acc"), sym("max_val")],
                                        vec![sym("set!"), sym("acc"), sym("max_val")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("acc"), sym("min_val")], vec![sym("ret"), sym("min_val")]],
                    vec![sym("if"), vec![sym(">"), sym("acc"), sym("max_val")], vec![sym("ret"), sym("max_val")]],
                    vec![sym("ret"), sym("acc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_parse_sim_seed",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let-mv"),
                vec![vec![sym("vp"), sym("i64")], vec![sym("vl"), sym("i64")]],
                vec![
                    sym("call"),
                    "rt_w2p_env_get",
                    vec![sym("val->i64"), vec![sym("data"), "acr_d_env_sim_seed"]],
                    19
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("vp"), 0], vec![sym("<="), sym("vl"), 0]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("acc"), sym("i64"), 0], vec![sym("i"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("vl")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("vp")], sym("i")]
                                    ]
                                ],
                                vec![sym("digit"), sym("i64"), vec![sym("-"), sym("c"), 48]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<"), sym("c"), 48], vec![sym(">"), sym("c"), 57]],
                                vec![sym("ret"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("acc"), vec![sym("udiv"), vec![sym("-"), -1, sym("digit")], 10]],
                                vec![sym("ret"), 0]
                            ],
                            vec![sym("set!"), sym("acc"), vec![sym("+"), vec![sym("*"), sym("acc"), 10], sym("digit")]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("ret"), sym("acc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sim_rand",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("rp"), sym("i64"), vec![sym("sym-addr"), "acr_sim_rng"]],
                    vec![sym("x0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("rp")], 0]],
                    vec![sym("x1"), sym("i64"), vec![sym("xor"), sym("x0"), vec![sym("shr"), sym("x0"), 12]]],
                    vec![sym("x2"), sym("i64"), vec![sym("xor"), sym("x1"), vec![sym("shl"), sym("x1"), 25]]],
                    vec![sym("x3"), sym("i64"), vec![sym("xor"), sym("x2"), vec![sym("shr"), sym("x2"), 27]]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rp")], 0, sym("x3")],
                vec![sym("ret"), vec![sym("*"), sym("x3"), 2685821657736338717]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_scrub_qwords",
            vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 0], 0],
                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 0, 0]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_scrub_tc",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_acr_scrub_qwords", sym("tc"), 64],
            vec![sym("call-void"), "rt_acr_scrub_qwords", vec![sym("+"), sym("tc"), 63392], 4],
            vec![sym("call-void"), "rt_acr_scrub_qwords", vec![sym("+"), sym("tc"), 65472], 8],
            vec![sym("call-void"), "rt_acr_scrub_qwords", vec![sym("+"), sym("tc"), 69632], 21],
            vec![sym("call-void"), "rt_acr_scrub_qwords", vec![sym("+"), sym("tc"), 122880], 16]
        ],
        vec![
            sym("routine"),
            "rt_acr_tc_ffi_release",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("cur"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70064]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70064]], 0, 0],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("cur"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                    vec![sym("sz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("sz"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("cur"), sym("sz")]
                                ],
                                vec![sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70080]], 0],
                    0
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70080]], 0, 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_slab_cold_push_locked",
            vec![vec![sym("stk"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cp"), sym("i64"), vec![sym("sym-addr"), "acr_slab_cold_pages"]],
                    vec![sym("pg"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cp")], 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("pg"), 0],
                        vec![sym(">="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pg")], 8], 510]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("np"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("np"), 0], vec![sym("u>"), sym("np"), -4096]],
                            vec![sym("ret")]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("np")], 0, sym("pg")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("np")], 8, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cp")], 0, sym("np")],
                        vec![sym("set!"), sym("pg"), sym("np")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("cnt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pg")], 8]]],
                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("pg")], sym("cnt"), 8, 16, sym("stk")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pg")], 8, vec![sym("+"), sym("cnt"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_slab_cold_pop_locked",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cp"), sym("i64"), vec![sym("sym-addr"), "acr_slab_cold_pages"]],
                    vec![sym("pg"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cp")], 0]]
                ],
                vec![sym("if"), vec![sym("=="), sym("pg"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![vec![sym("cnt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pg")], 8]]],
                    vec![
                        sym("if"),
                        vec![sym("<="), sym("cnt"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("cp")],
                                0,
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pg")], 0]
                            ],
                            vec![sym("sys-void"), sym("munmap"), sym("pg"), 4096],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ni"), sym("i64"), vec![sym("-"), sym("cnt"), 1]],
                            vec![
                                sym("stk"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("pg")], sym("ni"), 8, 16]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("ni"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("cp")],
                                    0,
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pg")], 0]
                                ],
                                vec![sym("sys-void"), sym("munmap"), sym("pg"), 4096]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pg")], 8, sym("ni")]
                        ],
                        vec![sym("ret"), sym("stk")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_alloc_actor_region",
            None,
            sym("->"),
            vec![sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("ssz"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_stack_bytes"]],
                            0
                        ]
                    ],
                    vec![
                        sym("nsz"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                            0
                        ]
                    ],
                    vec![
                        sym("slab"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("slab"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("slot_sz"),
                                sym("i64"),
                                vec![
                                    sym("+"),
                                    vec![
                                        sym("+"),
                                        sym("ssz"),
                                        vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 147456, 135168]
                                    ],
                                    sym("nsz")
                                ]
                            ],
                            vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("slot_sz"), 3, 34, -1, 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                            vec![sym("ret"), 0, 0, 0, 0]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("<"),
                                vec![
                                    sym("sys"),
                                    sym("mprotect"),
                                    sym("m"),
                                    vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096],
                                    0
                                ],
                                0
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("munmap"), sym("m"), sym("slot_sz")],
                                vec![sym("ret"), 0, 0, 0, 0]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tc"), sym("i64"), vec![sym("+"), sym("m"), sym("ssz")]],
                                vec![sym("ns"), sym("i64"), vec![sym("+"), sym("tc"), 123008]]
                            ],
                            vec![sym("ret"), sym("m"), sym("tc"), sym("ns"), vec![sym("+"), sym("ns"), sym("nsz")]]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("slot_sz"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![sym("+"), sym("ssz"), sym("nsz")],
                                vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 12288]
                            ]
                        ],
                        vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_slab_lock"]],
                        vec![sym("fp"), sym("i64"), vec![sym("sym-addr"), "acr_slab_free"]],
                        vec![sym("stk"), sym("i64"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("mslot"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124064]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("mslot"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("b"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_acr_mag_pop",
                                            sym("mslot"),
                                            112,
                                            120,
                                            sym("lk"),
                                            vec![sym("sym-addr"), "acr_slab_batches"]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("b"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("ns"), sym("i64"), vec![sym("+"), sym("b"), 896]]],
                                        vec![
                                            sym("ret"),
                                            vec![sym("-"), vec![sym("-"), sym("b"), sym("ssz")], 2560],
                                            0,
                                            sym("ns"),
                                            vec![sym("+"), sym("ns"), sym("nsz")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("b"),
                                sym("i64"),
                                vec![sym("call"), "rt_acr_glob_pop", sym("fp"), vec![sym("sym-addr"), "acr_slab_batches"], 112, 120]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("b"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_slab_warm_add_locked", -1],
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("ns"), sym("i64"), vec![sym("+"), sym("b"), 896]]],
                                    vec![
                                        sym("ret"),
                                        vec![sym("-"), vec![sym("-"), sym("b"), sym("ssz")], 2560],
                                        0,
                                        sym("ns"),
                                        vec![sym("+"), sym("ns"), sym("nsz")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("cstk"), sym("i64"), vec![sym("call"), "rt_acr_slab_cold_pop_locked"]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("cstk"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("ns"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("cstk"), sym("ssz")], 3456]]],
                                    vec![sym("ret"), sym("cstk"), 0, sym("ns"), vec![sym("+"), sym("ns"), sym("nsz")]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cur"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_cur"]], 0]
                            ],
                            vec![
                                sym("end"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_end"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("cur"), 0],
                                vec![sym("u>"), vec![sym("+"), sym("cur"), sym("slot_sz")], sym("end")]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("chunk_sz"), sym("i64"), vec![sym("*"), sym("slot_sz"), 256]],
                                    vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("chunk_sz"), 3, 34, -1, 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                        vec![sym("ret"), 0, 0, 0, 0]
                                    ]
                                ],
                                vec![sym("set!"), sym("cur"), sym("m")],
                                vec![sym("set!"), sym("end"), vec![sym("+"), sym("m"), sym("chunk_sz")]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_end"]],
                                    0,
                                    sym("end")
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("stk"), sym("cur")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_cur"]],
                            0,
                            vec![sym("+"), sym("cur"), sym("slot_sz")]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                    vec![
                        sym("let"),
                        vec![vec![sym("ns"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("stk"), sym("ssz")], 3456]]],
                        vec![sym("ret"), sym("stk"), 0, sym("ns"), vec![sym("+"), sym("ns"), sym("nsz")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_free_actor_region",
            vec![
                vec![sym("stk"), sym("i64")],
                vec![sym("tc"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("rb"), sym("i64")],
                vec![sym("ssz"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("stk"), 0], vec![sym("<="), sym("ssz"), 0]],
                vec![sym("ret")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("nsz"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                            0
                        ]
                    ],
                    vec![
                        sym("slab"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                            0
                        ]
                    ],
                    vec![sym("b"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("stk"), sym("ssz")], 2560]],
                    vec![
                        sym("cns"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("slab"), 0],
                            vec![sym("+"), sym("tc"), 123008],
                            vec![sym("+"), sym("b"), 896]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym("!="), sym("ns"), sym("cns")]],
                    vec![sym("sys-void"), sym("munmap"), sym("ns"), sym("nsz")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("rb"), 0],
                        vec![sym("!="), sym("rb"), vec![sym("+"), sym("cns"), sym("nsz")]]
                    ],
                    vec![sym("sys-void"), sym("munmap"), sym("rb"), 4096]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("slab"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_slab_lock"]],
                            vec![sym("fp"), sym("i64"), vec![sym("sym-addr"), "acr_slab_free"]],
                            vec![sym("mslot"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124064]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("mslot"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("call-void"),
                                    "rt_acr_mag_push",
                                    sym("mslot"),
                                    sym("b"),
                                    112,
                                    120,
                                    sym("lk"),
                                    vec![sym("sym-addr"), "acr_slab_batches"]
                                ],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("b")],
                            112,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0, sym("b")],
                        vec![sym("call-void"), "rt_acr_slab_warm_add_locked", 1],
                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tc"), vec![sym("+"), sym("stk"), sym("ssz")]],
                    vec![
                        sym("sys-void"),
                        sym("munmap"),
                        sym("stk"),
                        vec![
                            sym("+"),
                            vec![
                                sym("+"),
                                sym("ssz"),
                                vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 147456, 135168]
                            ],
                            sym("nsz")
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                        vec![sym("sys-void"), sym("munmap"), sym("stk"), sym("ssz")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_slab_warm_add_locked",
            vec![vec![sym("delta"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_warm_count"]]]],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    sym("p"),
                    0,
                    vec![sym("+"), vec![sym("load"), sym("i64"), sym("p"), 0], sym("delta")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_slab_detach_excess",
            vec![vec![sym("gb"), sym("i64")], vec![sym("fp"), sym("i64")], vec![sym("keep"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("bp"), sym("i64"), sym("gb")],
                    vec![sym("sp"), sym("i64"), sym("fp")],
                    vec![sym("room"), sym("i64"), sym("keep")]
                ],
                vec![
                    sym("while"),
                    vec![sym(">="), sym("room"), 32],
                    vec![
                        sym("let"),
                        vec![vec![sym("b"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bp")], 0]]],
                        vec![sym("if"), vec![sym("=="), sym("b"), 0], vec![sym("break")]],
                        vec![sym("set!"), sym("bp"), vec![sym("+"), sym("b"), 120]],
                        vec![sym("set!"), sym("room"), vec![sym("-"), sym("room"), 32]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("b"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bp")], 0]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("b"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("bp")],
                                0,
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("b")], 120]
                            ],
                            vec![sym("call-void"), "rt_acr_slab_warm_add_locked", -32],
                            vec![sym("ret"), sym("b")]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("room"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("s"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]]],
                        vec![sym("if"), vec![sym("=="), sym("s"), 0], vec![sym("ret"), 0]],
                        vec![sym("set!"), sym("sp"), vec![sym("+"), sym("s"), 112]],
                        vec![sym("set!"), sym("room"), vec![sym("-"), sym("room"), 1]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("s"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("s"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("last"), sym("i64"), sym("s")], vec![sym("k"), sym("i64"), 1]],
                            vec![
                                sym("while"),
                                vec![
                                    sym("and"),
                                    vec![sym("<"), sym("k"), 32],
                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("last")], 112], 0]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("last"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("last")], 112]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("sp")],
                                0,
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("last")], 112]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("last")], 112, 0],
                            vec![sym("call-void"), "rt_acr_slab_warm_add_locked", vec![sym("-"), 0, sym("k")]]
                        ]
                    ],
                    vec![sym("ret"), sym("s")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_slab_reclaim_yield",
            vec![
                vec![sym("w"), sym("i64")],
                vec![sym("wseq_s"), sym("i64")],
                vec![sym("dl"), sym("i64")],
                vec![sym("epfd"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32],
                    sym("wseq_s")
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("dl"), 0],
                vec![
                    sym("let"),
                    vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("dl")]],
                        vec![sym("ret"), 1]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym(">="), sym("epfd"), 0],
                vec![
                    sym("if"),
                    vec![sym(">"), vec![sym("call"), "rt_w1s_ppoll_fd", sym("epfd"), 1, 0], 0],
                    vec![sym("ret"), 1]
                ]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_acr_slab_reclaim_idle",
            vec![vec![sym("w"), sym("i64")], vec![sym("wseq_s"), sym("i64")], vec![sym("dl"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("ssz"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_stack_bytes"]],
                            0
                        ]
                    ],
                    vec![
                        sym("nsz"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                            0
                        ]
                    ],
                    vec![
                        sym("slot_sz"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), sym("ssz"), sym("nsz")],
                            vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 12288]
                        ]
                    ],
                    vec![
                        sym("pcap"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_pool_cap"]], 0]
                    ],
                    vec![sym("keep"), sym("i64"), vec![sym("if"), vec![sym("<="), sym("pcap"), 16], 0, 64]],
                    vec![sym("warm"), sym("i64"), vec![sym("sym-addr"), "acr_slab_warm_count"]],
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_slab_lock"]],
                    vec![sym("gb"), sym("i64"), vec![sym("sym-addr"), "acr_slab_batches"]],
                    vec![sym("fp"), sym("i64"), vec![sym("sym-addr"), "acr_slab_free"]],
                    vec![sym("sp_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 256]]],
                    vec![
                        sym("shs"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                            0
                        ]
                    ],
                    vec![sym("wid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72]],
                    vec![
                        sym("sh"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("shs"), 0],
                                vec![sym(">="), sym("wid"), 0],
                                vec![
                                    sym("<"),
                                    sym("wid"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nwshards"]],
                                        0
                                    ]
                                ]
                            ],
                            vec![sym("+"), sym("shs"), vec![sym("shl"), sym("wid"), 7]],
                            0
                        ]
                    ],
                    vec![
                        sym("epfd"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("sh"), 0],
                                vec![sym(">"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 32], 0]
                            ],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 8],
                            -1
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("pcap"), 16],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("mslot"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48], 124064]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![
                                sym("and"),
                                vec![sym(">"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("mslot")], 8], sym("pcap")],
                                vec![
                                    sym("=="),
                                    vec![sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
                                    0
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("b"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("mslot")], 0]],
                                    vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("b")], 112]],
                                    vec![sym("s0"), sym("i64"), vec![sym("-"), vec![sym("-"), sym("b"), sym("ssz")], 2560]]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("mslot")], 0, sym("nxt")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("mslot")],
                                    8,
                                    vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("mslot")], 8], 1]
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_acr_madvise_inward",
                                    sym("s0"),
                                    vec![sym("+"), sym("s0"), sym("slot_sz")]
                                ],
                                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                                vec![sym("call-void"), "rt_acr_slab_cold_push_locked", sym("s0")],
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![
                        sym("and"),
                        vec![
                            sym(">"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("warm")], 0],
                            sym("keep")
                        ],
                        vec![
                            sym("=="),
                            vec![sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
                            0
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("batch"), sym("i64"), 0], vec![sym("cnt"), sym("i64"), 0]],
                        vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![
                                    sym("=="),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32],
                                    sym("wseq_s")
                                ],
                                vec![sym(">"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("warm")], 0], sym("keep")]
                            ],
                            vec![
                                sym("set!"),
                                sym("batch"),
                                vec![sym("call"), "rt_acr_slab_detach_excess", sym("gb"), sym("fp"), sym("keep")]
                            ]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                        vec![sym("if"), vec![sym("=="), sym("batch"), 0], vec![sym("break")]],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), sym("batch")]],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 112]],
                                        vec![sym("s0"), sym("i64"), vec![sym("-"), vec![sym("-"), sym("cur"), sym("ssz")], 2560]]
                                    ],
                                    vec![
                                        sym("call-void"),
                                        "rt_acr_madvise_inward",
                                        sym("s0"),
                                        vec![sym("+"), sym("s0"), sym("slot_sz")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("cnt"), 32],
                                        vec![
                                            sym("progn"),
                                            vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("sp_buf")], sym("cnt"), 8, 0, sym("s0")],
                                            vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                                            vec![sym("call-void"), "rt_acr_slab_cold_push_locked", sym("s0")],
                                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("cnt"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("j"), sym("i64"), 0]],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("j"), sym("cnt")],
                                        vec![
                                            sym("call-void"),
                                            "rt_acr_slab_cold_push_locked",
                                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("sp_buf")], sym("j"), 8, 0]
                                        ],
                                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("tlk"), sym("i64"), vec![sym("sym-addr"), "acr_tcp_lock"]],
                        vec![sym("tgb"), sym("i64"), vec![sym("sym-addr"), "acr_tcp_batches"]],
                        vec![sym("keep_b"), sym("i64"), vec![sym("if"), vec![sym("<="), sym("pcap"), 16], 0, 2]]
                    ],
                    vec![
                        sym("while"),
                        vec![
                            sym("and"),
                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("tgb")], 0], 0],
                            vec![
                                sym("=="),
                                vec![sym("call"), "rt_acr_slab_reclaim_yield", sym("w"), sym("wseq_s"), sym("dl"), sym("epfd")],
                                0
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("tb"), sym("i64"), 0]],
                            vec![sym("call-void"), "rt_spin_lock", sym("tlk")],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32],
                                    sym("wseq_s")
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("prev"), sym("i64"), 0],
                                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tgb")], 0]],
                                        vec![sym("seen"), sym("i64"), 0]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("<"), sym("seen"), sym("keep_b")]],
                                        vec![sym("set!"), sym("prev"), sym("cur")],
                                        vec![
                                            sym("set!"),
                                            sym("cur"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 122952]], 0]
                                        ],
                                        vec![sym("set!"), sym("seen"), vec![sym("+"), sym("seen"), 1]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("cur"), 0],
                                            vec![
                                                sym("=="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 122992]], 0],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("nxt"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 122952]], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("prev"), 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tgb")], 0, sym("nxt")],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("prev"), 122952]],
                                                    0,
                                                    sym("nxt")
                                                ]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 122952]], 0, 0],
                                            vec![sym("set!"), sym("tb"), sym("cur")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_spin_unlock", sym("tlk")],
                            vec![sym("if"), vec![sym("=="), sym("tb"), 0], vec![sym("break")]],
                            vec![
                                sym("let"),
                                vec![vec![sym("c"), sym("i64"), sym("tb")]],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("c"), 0],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("nx"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("c"), 122944]], 0]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_acr_tc_drop_cold_pages", sym("c")],
                                        vec![sym("set!"), sym("c"), sym("nx")]
                                    ]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tb"), 122992]], 0, 1],
                            vec![sym("call-void"), "rt_spin_lock", sym("tlk")],
                            vec![
                                sym("let"),
                                vec![vec![sym("tail"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tgb")], 0]]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("tail"), 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tgb")], 0, sym("tb")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("!="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tail"), 122952]], 0],
                                                0
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("tail"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tail"), 122952]], 0]
                                            ]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tail"), 122952]],
                                            0,
                                            sym("tb")
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_spin_unlock", sym("tlk")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_glob_pop",
            vec![
                vec![sym("fp"), sym("i64")],
                vec![sym("gbatch"), sym("i64")],
                vec![sym("link"), sym("i64")],
                vec![sym("blink"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("h"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("fp")],
                            0,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("h"), sym("link")]], 0]
                        ],
                        vec![sym("ret"), sym("h")]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("b"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("gbatch")], 0]]],
                vec![sym("if"), vec![sym("=="), sym("b"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("gbatch")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("b"), sym("blink")]], 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("fp")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("b"), sym("link")]], 0]
                ],
                vec![sym("ret"), sym("b")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tc_get",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_tcp_lock"]],
                    vec![sym("fp"), sym("i64"), vec![sym("sym-addr"), "acr_tcp_free"]],
                    vec![sym("batches"), sym("i64"), vec![sym("sym-addr"), "acr_tcp_batches"]],
                    vec![sym("mslot"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124088]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("mslot"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("tc"),
                                sym("i64"),
                                vec![sym("call"), "rt_acr_mag_pop", sym("mslot"), 122944, 122952, sym("lk"), sym("batches")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("tc"), 0], vec![sym("ret"), sym("tc")]]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("tc"),
                            sym("i64"),
                            vec![sym("call"), "rt_acr_glob_pop", sym("fp"), sym("batches"), 122944, 122952]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("tc"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret"), sym("tc")]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("cur"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_cur"]], 0]
                        ],
                        vec![
                            sym("end"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_end"]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("cur"), sym("end")],
                        vec![
                            sym("let"),
                            vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 4325376, 3, 34, -1, 0]]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret"), 0]]
                            ],
                            vec![sym("set!"), sym("cur"), sym("m")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_end"]],
                                0,
                                vec![sym("+"), sym("m"), 4325376]
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_cur"]],
                        0,
                        vec![sym("+"), sym("cur"), 135168]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                    vec![sym("ret"), sym("cur")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_madvise_pages",
            vec![vec![sym("lo"), sym("i64")], vec![sym("hi"), sym("i64")], vec![sym("pg"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("a"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("+"), sym("lo"), vec![sym("-"), sym("pg"), 1]],
                            vec![sym("-"), 0, sym("pg")]
                        ]
                    ],
                    vec![sym("b"), sym("i64"), vec![sym("and"), sym("hi"), vec![sym("-"), 0, sym("pg")]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("a"), sym("b")],
                    vec![sym("call"), "rt_acr_madvise", sym("a"), vec![sym("-"), sym("b"), sym("a")], 4]
                ],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_madvise_inward",
            vec![vec![sym("lo"), sym("i64")], vec![sym("hi"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("pg"), sym("i64"), 0]],
                vec![
                    sym("impl"),
                    vec![sym("apple"), vec![sym("set!"), sym("pg"), 16384]],
                    vec![
                        sym("portable"),
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("pg"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_pgsz"]], 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("pg"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("pg"), vec![sym("call"), "rt_acr_probe_pagesz"]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("pg"), 0],
                                        vec![
                                            sym("store-rel"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_pgsz"]],
                                            0,
                                            sym("pg")
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_madvise_pages", sym("lo"), sym("hi"), sym("pg")],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tc_drop_cold_pages",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("pg"), sym("i64"), 0],
                    vec![
                        sym("room"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("u<"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69936]], 0],
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69944]], 0]
                            ],
                            1,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("impl"),
                    vec![sym("apple"), vec![sym("set!"), sym("pg"), 16384]],
                    vec![
                        sym("portable"),
                        vec![
                            sym("set!"),
                            sym("pg"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_pgsz"]], 0]
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("pg"), 0], vec![sym("ret")]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("room"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-void"),
                            "rt_acr_madvise_pages",
                            sym("tc"),
                            vec![sym("+"), sym("tc"), 69632],
                            sym("pg")
                        ],
                        vec![
                            sym("call-void"),
                            "rt_acr_madvise_pages",
                            vec![sym("+"), sym("tc"), 73728],
                            vec![sym("+"), sym("tc"), 122880],
                            sym("pg")
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_acr_madvise_pages",
                        sym("tc"),
                        vec![sym("+"), sym("tc"), 122880],
                        sym("pg")
                    ]
                ],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tc_put",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_tcp_lock"]],
                    vec![sym("fp"), sym("i64"), vec![sym("sym-addr"), "acr_tcp_free"]],
                    vec![sym("mslot"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124088]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("mslot"), 0],
                        vec![
                            sym(">="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_cache"]], 0],
                            64
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("mslot"), 24]]],
                            vec![sym("d"), sym("i64"), vec![sym("-"), vec![sym("load"), sym("i64"), sym("dp"), 0], 1]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("d"), -16],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), sym("dp"), 0, 0],
                                vec![
                                    sym("xadd"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]],
                                    0,
                                    sym("d")
                                ]
                            ],
                            vec![sym("store"), sym("i64"), sym("dp"), 0, sym("d")]
                        ]
                    ],
                    vec![
                        sym("xadd"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]],
                        0,
                        -1
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122992]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 123000]], 0, 0],
                vec![
                    sym("if"),
                    vec![
                        sym("<="),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_pool_cap"]], 0],
                        16
                    ],
                    vec![sym("call-void"), "rt_acr_tc_drop_cold_pages", sym("tc")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("mslot"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-void"),
                            "rt_acr_mag_push",
                            sym("mslot"),
                            sym("tc"),
                            122944,
                            122952,
                            sym("lk"),
                            vec![sym("sym-addr"), "acr_tcp_batches"]
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122944]],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0, sym("tc")],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tc_fresh",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_acr_tc_alloc"]]],
                vec![sym("if"), vec![sym("=="), sym("tc"), 0], vec![sym("ret"), 0]],
                vec![sym("call-void"), "rt_acr_clear_tc", sym("tc")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 0, sym("tc")],
                vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("tc")], 65480, vec![None]],
                vec![sym("ret"), sym("tc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tc_alloc",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_acr_tc_get"]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tc"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("mslot"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124088]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("mslot"), 0],
                                vec![
                                    sym(">="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_cache"]], 0],
                                    64
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("mslot"), 24]]],
                                    vec![sym("d"), sym("i64"), vec![sym("+"), vec![sym("load"), sym("i64"), sym("dp"), 0], 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("d"), 16],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), sym("dp"), 0, 0],
                                        vec![
                                            sym("xadd"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]],
                                            0,
                                            sym("d")
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("d")]
                                ]
                            ],
                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]], 0, 1]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("tc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_fn_needs_tc",
            vec![vec![sym("fn"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("obj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fn")], 4]],
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("hp"), sym("i64"), vec![sym("hp-get")]],
                    vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                    vec![sym("ob"), sym("i64"), vec![sym("tc-load"), sym("old-bump")]]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("ns"), 0],
                                vec![sym("u>="), sym("obj"), sym("ns")],
                                vec![sym("u<"), sym("obj"), sym("hp")]
                            ],
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("os"), 0],
                                vec![sym("u>="), sym("obj"), sym("os")],
                                vec![sym("u<"), sym("obj"), sym("ob")]
                            ]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tc_clean",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tc")]]],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 208], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 200], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 320], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 400], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 65472], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 65496], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 69632], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 70040], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 70056], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 70064], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 122904], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("tp"), 122984], 0]
                        ],
                        0,
                        1
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tc_snapshot",
            vec![vec![sym("tc"), sym("i64")], vec![sym("b"), sym("i64")], vec![sym("restore"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("restore"), 0],
                vec![
                    sym("progn"),
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), sym("b")],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122880]],
                        112
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 112]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 8]],
                        504
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 616]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63392]],
                        32
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 648]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65472]],
                        64
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 712]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69632]],
                        168
                    ]
                ],
                vec![
                    sym("progn"),
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122880]],
                        vec![sym("i64->ptr"), sym("b")],
                        112
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 8]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 112]],
                        504
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63392]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 616]],
                        32
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65472]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 648]],
                        64
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69632]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("b"), 712]],
                        168
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 0, sym("tc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_cblk_alloc",
            vec![vec![sym("cls"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_cblk_lock"]],
                    vec![
                        sym("fp"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("sym-addr"), "acr_cblk_free"], vec![sym("shl"), sym("cls"), 3]]
                    ],
                    vec![
                        sym("gb"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("sym-addr"), "acr_cblk_batches"], vec![sym("shl"), sym("cls"), 3]]
                    ],
                    vec![sym("bsz"), sym("i64"), vec![sym("shl"), vec![sym("+"), sym("cls"), 1], 6]],
                    vec![
                        sym("mslot"),
                        sym("i64"),
                        vec![sym("call"), "rt_acr_mag_slot", vec![sym("+"), 124128, vec![sym("shl"), sym("cls"), 4]]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("mslot"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("mb"),
                                sym("i64"),
                                vec![sym("call"), "rt_acr_mag_pop", sym("mslot"), 0, 8, sym("lk"), sym("gb")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("mb"), 0], vec![sym("ret"), sym("mb")]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("bp"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124640]],
                                vec![sym("p"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bp")], 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("p"), 0],
                                    vec![
                                        sym("u>"),
                                        vec![sym("+"), sym("p"), sym("bsz")],
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bp")], 8]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 262144, 3, 32802, -1, 0]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                        vec![sym("ret"), 0]
                                    ],
                                    vec![sym("set!"), sym("p"), sym("m")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("bp")],
                                        8,
                                        vec![sym("+"), sym("m"), 262144]
                                    ]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("bp")],
                                0,
                                vec![sym("+"), sym("p"), sym("bsz")]
                            ],
                            vec![sym("ret"), sym("p")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("let"),
                    vec![vec![sym("gbk"), sym("i64"), vec![sym("call"), "rt_acr_glob_pop", sym("fp"), sym("gb"), 0, 8]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("gbk"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                            vec![sym("ret"), sym("gbk")]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("p"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_cblk_ptr"]], 0]
                        ],
                        vec![
                            sym("e"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_cblk_end"]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("p"), 0],
                            vec![sym("u>"), vec![sym("+"), sym("p"), sym("bsz")], sym("e")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 1048576, 3, 34, -1, 0]]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret"), 0]]
                            ],
                            vec![sym("set!"), sym("p"), sym("m")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_cblk_end"]],
                                0,
                                vec![sym("+"), sym("m"), 1048576]
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_cblk_ptr"]],
                        0,
                        vec![sym("+"), sym("p"), sym("bsz")]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                    vec![sym("ret"), sym("p")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_cblk_shrink",
            vec![vec![sym("b"), sym("i64")], vec![sym("ncls"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cls"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("b")], 0]],
                    vec![sym("bp"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124640]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("bp"), 0], vec![sym(">="), sym("ncls"), sym("cls")]],
                    vec![sym("ret")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bp")], 0],
                        vec![sym("+"), sym("b"), vec![sym("shl"), vec![sym("+"), sym("cls"), 1], 6]]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("bp")],
                            0,
                            vec![sym("+"), sym("b"), vec![sym("shl"), vec![sym("+"), sym("ncls"), 1], 6]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("b")], 0, sym("ncls")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_cblk_free",
            vec![vec![sym("b"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cls"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("b")], 0]],
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_cblk_lock"]],
                    vec![
                        sym("fp"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("sym-addr"), "acr_cblk_free"], vec![sym("shl"), sym("cls"), 3]]
                    ],
                    vec![
                        sym("mslot"),
                        sym("i64"),
                        vec![sym("call"), "rt_acr_mag_slot", vec![sym("+"), 124128, vec![sym("shl"), sym("cls"), 4]]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("mslot"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-void"),
                            "rt_acr_mag_push",
                            sym("mslot"),
                            sym("b"),
                            0,
                            8,
                            sym("lk"),
                            vec![sym("+"), vec![sym("sym-addr"), "acr_cblk_batches"], vec![sym("shl"), sym("cls"), 3]]
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("b")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0, sym("b")],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_nz_range",
            vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0], vec![sym("c"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 0], 0],
                        vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("c")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_snap_nnz",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("+"),
                    vec![
                        sym("+"),
                        vec![
                            sym("+"),
                            vec![sym("call"), "rt_acr_nz_range", vec![sym("+"), sym("tc"), 122880], 14],
                            vec![sym("call"), "rt_acr_nz_range", vec![sym("+"), sym("tc"), 8], 63]
                        ],
                        vec![
                            sym("+"),
                            vec![sym("call"), "rt_acr_nz_range", vec![sym("+"), sym("tc"), 63392], 4],
                            vec![sym("call"), "rt_acr_nz_range", vec![sym("+"), sym("tc"), 65472], 8]
                        ]
                    ],
                    vec![sym("call"), "rt_acr_nz_range", vec![sym("+"), sym("tc"), 69632], 21]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_spk_pack",
            vec![
                vec![sym("p"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("bm"), sym("i64")],
                vec![sym("bit0"), sym("i64")],
                vec![sym("d"), sym("i64")],
                vec![sym("lim"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("d"), 0], vec![sym("ret"), 0]],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0], vec![sym("q"), sym("i64"), sym("d")]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("v"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 8, 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("v"), 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("bit"), sym("i64"), vec![sym("+"), sym("bit0"), sym("i")]],
                                    vec![
                                        sym("wp"),
                                        sym("i64"),
                                        vec![sym("+"), sym("bm"), vec![sym("shl"), vec![sym("shr"), sym("bit"), 6], 3]]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("u>"), vec![sym("+"), sym("q"), 8], sym("lim")], vec![sym("ret"), 0]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("wp")],
                                    0,
                                    vec![
                                        sym("or"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 0],
                                        vec![sym("shl"), 1, vec![sym("and"), sym("bit"), 63]]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("q")], 0, sym("v")],
                                vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), 8]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("q")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_spk_unpack",
            vec![
                vec![sym("p"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("bm"), sym("i64")],
                vec![sym("bit0"), sym("i64")],
                vec![sym("q0"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0], vec![sym("q"), sym("i64"), sym("q0")]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("let"),
                        vec![vec![sym("bit"), sym("i64"), vec![sym("+"), sym("bit0"), sym("i")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        vec![
                                            sym("i64->ptr"),
                                            vec![sym("+"), sym("bm"), vec![sym("shl"), vec![sym("shr"), sym("bit"), 6], 3]]
                                        ],
                                        0
                                    ],
                                    vec![sym("shl"), 1, vec![sym("and"), sym("bit"), 63]]
                                ],
                                0
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("storex"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("p")],
                                    sym("i"),
                                    8,
                                    0,
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("q")], 0]
                                ],
                                vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), 8]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("q")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_snap_sparse",
            vec![
                vec![sym("tc"), sym("i64")],
                vec![sym("s"), sym("i64")],
                vec![sym("restore"), sym("i64")],
                vec![sym("lim"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("restore"), 0],
                vec![
                    sym("progn"),
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("s")], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("s")], 8, 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("d0"),
                                sym("i64"),
                                vec![
                                    sym("call"),
                                    "rt_acr_spk_pack",
                                    vec![sym("+"), sym("tc"), 122880],
                                    14,
                                    sym("s"),
                                    0,
                                    vec![sym("+"), sym("s"), 16],
                                    sym("lim")
                                ]
                            ],
                            vec![
                                sym("d1"),
                                sym("i64"),
                                vec![
                                    sym("call"),
                                    "rt_acr_spk_pack",
                                    vec![sym("+"), sym("tc"), 8],
                                    63,
                                    sym("s"),
                                    14,
                                    sym("d0"),
                                    sym("lim")
                                ]
                            ],
                            vec![
                                sym("d2"),
                                sym("i64"),
                                vec![
                                    sym("call"),
                                    "rt_acr_spk_pack",
                                    vec![sym("+"), sym("tc"), 63392],
                                    4,
                                    sym("s"),
                                    77,
                                    sym("d1"),
                                    sym("lim")
                                ]
                            ],
                            vec![
                                sym("d3"),
                                sym("i64"),
                                vec![
                                    sym("call"),
                                    "rt_acr_spk_pack",
                                    vec![sym("+"), sym("tc"), 65472],
                                    8,
                                    sym("s"),
                                    81,
                                    sym("d2"),
                                    sym("lim")
                                ]
                            ]
                        ],
                        vec![
                            sym("ret"),
                            vec![
                                sym("call"),
                                "rt_acr_spk_pack",
                                vec![sym("+"), sym("tc"), 69632],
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
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("q0"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_spk_unpack",
                            vec![sym("+"), sym("tc"), 122880],
                            14,
                            sym("s"),
                            0,
                            vec![sym("+"), sym("s"), 16]
                        ]
                    ],
                    vec![
                        sym("q1"),
                        sym("i64"),
                        vec![sym("call"), "rt_acr_spk_unpack", vec![sym("+"), sym("tc"), 8], 63, sym("s"), 14, sym("q0")]
                    ],
                    vec![
                        sym("q2"),
                        sym("i64"),
                        vec![sym("call"), "rt_acr_spk_unpack", vec![sym("+"), sym("tc"), 63392], 4, sym("s"), 77, sym("q1")]
                    ],
                    vec![
                        sym("q3"),
                        sym("i64"),
                        vec![sym("call"), "rt_acr_spk_unpack", vec![sym("+"), sym("tc"), 65472], 8, sym("s"), 81, sym("q2")]
                    ],
                    vec![
                        sym("q4"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_spk_unpack",
                            vec![sym("+"), sym("tc"), 69632],
                            21,
                            sym("s"),
                            89,
                            sym("q3")
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 0, sym("tc")],
                vec![sym("ret"), sym("q4")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_stk_detach",
            vec![vec![sym("act"), sym("i64")], vec![sym("atc"), sym("i64")], vec![sym("blk"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("stk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40]],
                    vec![
                        sym("top"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), sym("stk"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48]],
                            2560
                        ]
                    ],
                    vec![sym("srsp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24]],
                    vec![sym("used"), sym("i64"), vec![sym("-"), sym("top"), sym("srsp")]],
                    vec![sym("prev"), sym("i64"), sym("srsp")],
                    vec![
                        sym("fp"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), sym("srsp"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 40, 0]]
                            ],
                            0
                        ]
                    ],
                    vec![
                        sym("sv"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122920]], 0]
                    ],
                    vec![
                        sym("cap"),
                        sym("i64"),
                        vec![
                            sym("shl"),
                            vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0], 1],
                            6
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 24], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("atc")], 128], 0]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("<="), sym("used"), 0],
                        vec![sym(">"), sym("used"), 4096],
                        vec![sym("!="), vec![sym("and"), sym("used"), 7], 0]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u<"), sym("sv"), sym("srsp")],
                        vec![sym("u>"), vec![sym("+"), sym("sv"), 48], sym("top")]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("fp"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("fp"), 7], 0],
                            vec![sym("u<="), sym("fp"), sym("prev")],
                            vec![sym("u>"), vec![sym("+"), sym("fp"), 16], sym("top")]
                        ],
                        vec![sym("ret"), 0]
                    ],
                    vec![sym("set!"), sym("prev"), sym("fp")],
                    vec![sym("set!"), sym("fp"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("u>"),
                        vec![
                            sym("+"),
                            vec![sym("+"), 96, vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 16]],
                            sym("used")
                        ],
                        sym("cap")
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("soff"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                64,
                                vec![
                                    sym("and"),
                                    vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 16], 15],
                                    -16
                                ]
                            ]
                        ],
                        vec![
                            sym("send"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_snap_sparse",
                                sym("atc"),
                                vec![sym("+"), sym("blk"), sym("soff")],
                                0,
                                vec![sym("+"), sym("blk"), vec![sym("and"), vec![sym("-"), sym("cap"), sym("used")], -16]]
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("send"), 0], vec![sym("ret"), 0]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("stoff"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("+"), vec![sym("-"), sym("send"), sym("blk")], 15], -16]
                            ]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), sym("stoff")]],
                            vec![sym("i64->ptr"), sym("srsp")],
                            sym("used")
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 32, sym("used")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40, sym("top")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 48, sym("soff")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 56, sym("stoff")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 24, 1],
                        vec![
                            sym("call-void"),
                            "rt_acr_cblk_shrink",
                            sym("blk"),
                            vec![sym("shr"), vec![sym("-"), vec![sym("+"), sym("stoff"), sym("used")], 1], 6]
                        ],
                        vec![sym("ret"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_snap_word",
            vec![vec![sym("s"), sym("i64")], vec![sym("idx"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0], vec![sym("q"), sym("i64"), vec![sym("+"), sym("s"), 16]]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("idx")],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("s"), vec![sym("shl"), vec![sym("shr"), sym("i"), 6], 3]]],
                                    0
                                ],
                                vec![sym("shl"), 1, vec![sym("and"), sym("i"), 63]]
                            ],
                            0
                        ],
                        vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), 8]]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("and"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), sym("s"), vec![sym("shl"), vec![sym("shr"), sym("idx"), 6], 3]]
                                ],
                                0
                            ],
                            vec![sym("shl"), 1, vec![sym("and"), sym("idx"), 63]]
                        ],
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![sym("ret"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("q")], 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_stk_drop",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("blk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248]],
                    vec![
                        sym("sn"),
                        sym("i64"),
                        vec![sym("+"), sym("blk"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 48]]
                    ],
                    vec![sym("os"), sym("i64"), vec![sym("call"), "rt_acr_snap_word", sym("sn"), 18]],
                    vec![sym("oe"), sym("i64"), vec![sym("call"), "rt_acr_snap_word", sym("sn"), 19]]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                    vec![sym("sys-void"), sym("munmap"), sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248, 0],
                vec![sym("call-void"), "rt_acr_cblk_free", sym("blk")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_stk_attach",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("blk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248]],
                    vec![
                        sym("ntc"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_tc_oom"]], 0],
                                0
                            ],
                            vec![sym("call"), "rt_acr_tc_alloc"],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ntc"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_acr_stk_drop", sym("act")], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let-mv"),
                    vec![
                        vec![sym("stk"), sym("i64")],
                        vec![sym("_tc0"), sym("i64")],
                        vec![sym("ns"), sym("i64")],
                        vec![sym("rb"), sym("i64")]
                    ],
                    vec![sym("call"), "rt_acr_alloc_actor_region"],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("stk"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_acr_tc_put", sym("ntc")],
                            vec![sym("call-void"), "rt_acr_stk_drop", sym("act")],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48]],
                            vec![sym("top"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("stk"), sym("ssz")], 2560]],
                            vec![sym("used"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 32]],
                            vec![sym("otop"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40]],
                            vec![sym("ostk"), sym("i64"), vec![sym("-"), vec![sym("-"), sym("otop"), 2560], sym("ssz")]],
                            vec![sym("delta"), sym("i64"), vec![sym("-"), sym("top"), sym("otop")]],
                            vec![
                                sym("srsp"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24], sym("delta")]
                            ],
                            vec![
                                sym("nsz"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                                    0
                                ]
                            ],
                            vec![sym("x64"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 1, 0]],
                            vec![
                                sym("slot"),
                                sym("i64"),
                                vec![sym("+"), sym("srsp"), vec![sym("if"), vec![sym("!="), sym("x64"), 0], 40, 0]]
                            ]
                        ],
                        vec![sym("call-void"), "rt_acr_clear_tc", sym("ntc")],
                        vec![
                            sym("call"),
                            "rt_acr_snap_sparse",
                            sym("ntc"),
                            vec![sym("+"), sym("blk"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 48]],
                            1,
                            0
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("-"), sym("top"), sym("used")]],
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), sym("blk"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 56]]
                            ],
                            sym("used")
                        ],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("let"),
                                vec![vec![sym("ofp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0]]],
                                vec![sym("if"), vec![sym("=="), sym("ofp"), 0], vec![sym("break")]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("slot")],
                                    0,
                                    vec![sym("+"), sym("ofp"), sym("delta")]
                                ],
                                vec![sym("set!"), sym("slot"), vec![sym("+"), sym("ofp"), sym("delta")]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("sv"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 122920]], 0]
                                ],
                                vec![
                                    sym("mvm"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 224]], 0]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 122920]],
                                0,
                                vec![sym("+"), sym("sv"), sym("delta")]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("mvm"), sym("ostk")],
                                    vec![sym("u<"), sym("mvm"), sym("otop")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 224]],
                                    0,
                                    vec![sym("+"), sym("mvm"), sym("delta")]
                                ]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 16]], 0, sym("ns")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 24]],
                            0,
                            vec![sym("+"), sym("ns"), sym("nsz")]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 120]], 0, sym("rb")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 504]],
                            0,
                            vec![
                                sym("+"),
                                sym("stk"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_guard_bytes"]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), sym("srsp"), vec![sym("if"), vec![sym("!="), sym("x64"), 0], 24, 80]]
                            ],
                            0,
                            sym("ns")
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), sym("srsp"), vec![sym("if"), vec![sym("!="), sym("x64"), 0], 16, 72]]
                            ],
                            0,
                            vec![sym("+"), sym("ns"), sym("nsz")]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 24, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24, sym("srsp")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40, sym("stk")],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32, sym("ntc")],
                        vec![sym("ret"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sarg_try_inline",
            vec![vec![sym("args"), sym("val")]],
            sym("->"),
            vec![sym("i64"), sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("aw"), sym("i64"), vec![sym("val->i64"), sym("args")]]],
                vec![sym("if"), vec![sym("=="), sym("aw"), 7], vec![sym("ret"), 0, 0, 0]],
                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("aw"), 7], 1], vec![sym("ret"), -1, 0, 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("true_w"), sym("i64"), vec![sym("val->i64"), vec![sym("true")]]],
                        vec![
                            sym("a0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("aw"), 1]], 8]
                        ],
                        vec![
                            sym("tl1"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("aw"), 1]], 16]
                        ],
                        vec![sym("w0"), sym("i64"), 0],
                        vec![sym("p0"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), vec![sym("and"), sym("a0"), 7], 0],
                            vec![sym("=="), vec![sym("and"), sym("a0"), 7], 3],
                            vec![sym("=="), sym("a0"), 7],
                            vec![sym("=="), sym("a0"), sym("true_w")]
                        ],
                        vec![
                            sym("set!"),
                            sym("w0"),
                            vec![sym("if"), vec![sym("=="), sym("a0"), sym("true_w")], 6, sym("a0")]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("and"), sym("a0"), 7], 5],
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("and"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("a0"), 5]], 0],
                                        248
                                    ],
                                    72
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("set!"),
                                    sym("w0"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("a0"), 5]], 8]
                                ],
                                vec![sym("set!"), sym("p0"), 4]
                            ],
                            vec![sym("ret"), -1, 0, 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tl1"), 7],
                        vec![sym("ret"), vec![sym("or"), 1, sym("p0")], sym("w0"), 0]
                    ],
                    vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("tl1"), 7], 1], vec![sym("ret"), -1, 0, 0]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("tl2"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("tl1"), 1]], 16]
                            ]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("tl2"), 7], vec![sym("ret"), -1, 0, 0]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("a1"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("tl1"), 1]], 8]
                                ],
                                vec![sym("w1"), sym("i64"), 0],
                                vec![sym("p1"), sym("i64"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), vec![sym("and"), sym("a1"), 7], 0],
                                    vec![sym("=="), vec![sym("and"), sym("a1"), 7], 3],
                                    vec![sym("=="), sym("a1"), 7],
                                    vec![sym("=="), sym("a1"), sym("true_w")]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("w1"),
                                    vec![sym("if"), vec![sym("=="), sym("a1"), sym("true_w")], 6, sym("a1")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), vec![sym("and"), sym("a1"), 7], 5],
                                        vec![
                                            sym("=="),
                                            vec![
                                                sym("and"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("a1"), 5]], 0],
                                                248
                                            ],
                                            72
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("set!"),
                                            sym("w1"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("a1"), 5]], 8]
                                        ],
                                        vec![sym("set!"), sym("p1"), 8]
                                    ],
                                    vec![sym("ret"), -1, 0, 0]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("or"), vec![sym("or"), 2, sym("p0")], sym("p1")], sym("w0"), sym("w1")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sarg_compact",
            vec![vec![sym("m"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("u<="), sym("m"), 15], vec![sym("ret"), sym("m")]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("fl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 16]],
                    vec![sym("plen"), sym("i64"), vec![sym("and"), sym("fl"), 4294967295]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("shr"), sym("fl"), 32], 0],
                        vec![sym("u>"), sym("plen"), 232]
                    ],
                    vec![sym("ret"), sym("m")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_sarg_lock"]],
                        vec![sym("fp"), sym("i64"), vec![sym("sym-addr"), "acr_sarg_free"]],
                        vec![sym("slot"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124048]],
                        vec![sym("c"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("slot"), 0],
                        vec![
                            sym("set!"),
                            sym("c"),
                            vec![
                                sym("call"),
                                "rt_acr_mag_pop",
                                sym("slot"),
                                0,
                                16,
                                sym("lk"),
                                vec![sym("sym-addr"), "acr_sarg_batches"]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("c"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                            vec![
                                sym("set!"),
                                sym("c"),
                                vec![sym("call"), "rt_acr_glob_pop", sym("fp"), vec![sym("sym-addr"), "acr_sarg_batches"], 0, 16]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("c"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("p"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sarg_ptr"]], 0]
                                        ],
                                        vec![
                                            sym("e"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sarg_end"]], 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("p"), 0],
                                            vec![sym("u>"), vec![sym("+"), sym("p"), 256], sym("e")]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("nm"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 1048576, 3, 34, -1, 0]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("<="), sym("nm"), 0], vec![sym("u>"), sym("nm"), -4096]],
                                                vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret"), sym("m")]]
                                            ],
                                            vec![sym("set!"), sym("p"), sym("nm")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sarg_end"]],
                                                0,
                                                vec![sym("+"), sym("nm"), 1048576]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sarg_ptr"]],
                                        0,
                                        vec![sym("+"), sym("p"), 256]
                                    ],
                                    vec![sym("set!"), sym("c"), sym("p")]
                                ]
                            ],
                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 8, 256],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 16, sym("fl")],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("c"), 24]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 24]],
                        sym("plen")
                    ],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("m")],
                    vec![sym("ret"), sym("c")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sarg_free",
            vec![vec![sym("m"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("u<="), sym("m"), 15], vec![sym("ret")]],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 8], 256],
                vec![sym("tailcall"), "rt_w2p_msg_free", sym("m")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_sarg_lock"]],
                    vec![sym("fp"), sym("i64"), vec![sym("sym-addr"), "acr_sarg_free"]],
                    vec![sym("slot"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124048]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("slot"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-void"),
                            "rt_acr_mag_push",
                            sym("slot"),
                            sym("m"),
                            0,
                            16,
                            sym("lk"),
                            vec![sym("sym-addr"), "acr_sarg_batches"]
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("m")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0, sym("m")],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mag_slot",
            vec![vec![sym("off"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("w"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("w"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("ret"),
                    vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48], sym("off")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mag_pop",
            vec![
                vec![sym("slot"), sym("i64")],
                vec![sym("link"), sym("i64")],
                vec![sym("blink"), sym("i64")],
                vec![sym("glock"), sym("i64")],
                vec![sym("gbatch"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("h"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("slot")],
                            0,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("h"), sym("link")]], 0]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("slot")],
                            8,
                            vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 8], 1]
                        ],
                        vec![sym("ret"), sym("h")]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("gbatch")], 0], 0],
                vec![sym("ret"), 0]
            ],
            vec![sym("call-void"), "rt_spin_lock", sym("glock")],
            vec![
                sym("let"),
                vec![vec![sym("b"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("gbatch")], 0]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("b"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("gbatch")],
                            0,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("b"), sym("blink")]], 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("gbatch"), vec![sym("sym-addr"), "acr_slab_batches"]],
                            vec![sym("call-void"), "rt_acr_slab_warm_add_locked", -32]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("glock")],
                vec![sym("if"), vec![sym("=="), sym("b"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("slot")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("b"), sym("link")]], 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 8, 31],
                vec![sym("ret"), sym("b")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mag_push",
            vec![
                vec![sym("slot"), sym("i64")],
                vec![sym("node"), sym("i64")],
                vec![sym("link"), sym("i64")],
                vec![sym("blink"), sym("i64")],
                vec![sym("glock"), sym("i64")],
                vec![sym("gbatch"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("node"), sym("link")]],
                0,
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0]
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0, sym("node")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("c"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 8], 1]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("c"), 64],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 8, sym("c")],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("last"), sym("i64"), sym("node")], vec![sym("i"), sym("i64"), 1]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), 32],
                        vec![
                            sym("set!"),
                            sym("last"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("last"), sym("link")]], 0]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("slot")],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("last"), sym("link")]], 0]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 8, 32],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("last"), sym("link")]],
                        0,
                        0
                    ],
                    vec![sym("call-void"), "rt_spin_lock", sym("glock")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("node"), sym("blink")]],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("gbatch")], 0]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("gbatch")], 0, sym("node")],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("gbatch"), vec![sym("sym-addr"), "acr_slab_batches"]],
                        vec![sym("call-void"), "rt_acr_slab_warm_add_locked", 32]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("glock")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_desc_alloc",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_desc_lock"]],
                    vec![sym("pp"), sym("i64"), vec![sym("sym-addr"), "acr_desc_ptr"]],
                    vec![sym("pe"), sym("i64"), vec![sym("sym-addr"), "acr_desc_end"]],
                    vec![sym("fp"), sym("i64"), vec![sym("sym-addr"), "acr_desc_free"]],
                    vec![sym("slot"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124032]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("slot"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("mp"),
                                sym("i64"),
                                vec![
                                    sym("call"),
                                    "rt_acr_mag_pop",
                                    sym("slot"),
                                    160,
                                    168,
                                    sym("lk"),
                                    vec![sym("sym-addr"), "acr_desc_batches"]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("mp"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_clear_desc", sym("mp")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("mp")], 208, 1],
                                vec![sym("ret"), sym("mp")]
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("free"),
                            sym("i64"),
                            vec![sym("call"), "rt_acr_glob_pop", sym("fp"), vec![sym("sym-addr"), "acr_desc_batches"], 160, 168]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("free"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                            vec![sym("call-void"), "rt_acr_clear_desc", sym("free")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("free")], 208, 1],
                            vec![sym("ret"), sym("free")]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 0]],
                        vec![sym("e"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pe")], 0]],
                        vec![sym("want"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("slot"), 0], 8192, 256]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("p"), 0],
                            vec![sym("u>"), vec![sym("+"), sym("p"), sym("want")], sym("e")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 1048576, 3, 34, -1, 0]]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret"), 0]]
                            ],
                            vec![sym("set!"), sym("p"), sym("m")],
                            vec![sym("set!"), sym("e"), vec![sym("+"), sym("m"), 1048576]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pe")], 0, sym("e")]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("pp")],
                        0,
                        vec![sym("+"), sym("p"), sym("want")]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("slot"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("i"), sym("i64"), 1]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), 32],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("d"), sym("i64"), vec![sym("+"), sym("p"), vec![sym("*"), sym("i"), 256]]]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("d")],
                                        160,
                                        vec![sym("if"), vec![sym("<"), sym("i"), 31], vec![sym("+"), sym("d"), 256], 0]
                                    ]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0, vec![sym("+"), sym("p"), 256]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 8, 31]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 208, 1],
                    vec![sym("ret"), sym("p")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_desc_recycle",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_desc_lock"]],
                    vec![sym("fp"), sym("i64"), vec![sym("sym-addr"), "acr_desc_free"]],
                    vec![sym("slot"), sym("i64"), vec![sym("call"), "rt_acr_mag_slot", 124032]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("slot"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-void"),
                            "rt_acr_mag_push",
                            sym("slot"),
                            sym("act"),
                            160,
                            168,
                            sym("lk"),
                            vec![sym("sym-addr"), "acr_desc_batches"]
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("act")],
                    160,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0, sym("act")],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tbl_ensure",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tp"), sym("i64"), vec![sym("sym-addr"), "acr_tbl_ptr"]],
                    vec![sym("tbl"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("tp")], 0]]
                ],
                vec![sym("if"), vec![sym("!="), sym("tbl"), 0], vec![sym("ret"), sym("tbl")]],
                vec![
                    sym("let"),
                    vec![vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_tbl_lock"]]],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("set!"),
                        sym("tbl"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("tp")], 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("tbl"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                            vec![sym("ret"), sym("tbl")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 540672, 3, 34, -1, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                vec![sym("call-void"), "rt_gc_oom"],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("tp")], 0, sym("m")],
                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                        vec![sym("ret"), sym("m")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tbl_insert",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tbl"), sym("i64"), vec![sym("call"), "rt_acr_tbl_ensure"]]],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("lid"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0], 4294967295]
                        ],
                        vec![sym("bkt"), sym("i64"), vec![sym("and"), sym("lid"), 65535]],
                        vec![
                            sym("lk"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![sym("+"), sym("tbl"), 524288],
                                vec![sym("shl"), vec![sym("and"), sym("bkt"), 255], 6]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("let"),
                        vec![vec![sym("bkts"), sym("ptr"), vec![sym("i64->ptr"), sym("tbl")]]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("act")],
                            160,
                            vec![sym("loadx"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0]
                        ],
                        vec![sym("storex"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0, sym("act")]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tbl_lookup",
            vec![vec![sym("local_id"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("local_id"), 1],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("main"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_main_act"]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("main"), 0],
                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("main")], 208, 1]
                    ],
                    vec![sym("ret"), sym("main")]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tbl_ptr"]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("lid"), sym("i64"), vec![sym("and"), sym("local_id"), 4294967295]],
                        vec![sym("bkt"), sym("i64"), vec![sym("and"), sym("lid"), 65535]],
                        vec![
                            sym("lk"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![sym("+"), sym("tbl"), 524288],
                                vec![sym("shl"), vec![sym("and"), sym("bkt"), 255], 6]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cur"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("tbl")], sym("bkt"), 8, 0]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("cur"), 0],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], sym("lid")],
                                vec![
                                    sym("progn"),
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 208, 1],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    vec![sym("ret"), sym("cur")]
                                ]
                            ],
                            vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 160]]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tbl_unlink",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tbl_ptr"]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("lid"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0], 4294967295]
                        ],
                        vec![sym("bkt"), sym("i64"), vec![sym("and"), sym("lid"), 65535]],
                        vec![
                            sym("lk"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![sym("+"), sym("tbl"), 524288],
                                vec![sym("shl"), vec![sym("and"), sym("bkt"), 255], 6]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cur"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("tbl")], sym("bkt"), 8, 0]
                            ],
                            vec![sym("prev"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("cur"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 160]]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("cur"), sym("act")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("prev"), 0],
                                            vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("tbl")], sym("bkt"), 8, 0, sym("nxt")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 160, sym("nxt")]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 160, 0],
                                        vec![sym("break")]
                                    ]
                                ],
                                vec![sym("set!"), sym("prev"), sym("cur")],
                                vec![sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_runq_push_locked",
            vec![vec![sym("w"), sym("i64")], vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]],
                    vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]]
                ],
                vec![sym("store"), sym("i64"), sym("ap"), 56, 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("wp"),
                    152,
                    vec![sym("+"), vec![sym("load"), sym("i64"), sym("wp"), 152], 1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tl"), sym("i64"), vec![sym("load"), sym("i64"), sym("wp"), 16]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tl"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), sym("wp"), 8, sym("act")],
                            vec![sym("store"), sym("i64"), sym("wp"), 16, sym("act")]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], 56, sym("act")],
                            vec![sym("store"), sym("i64"), sym("wp"), 16, sym("act")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_theap_up",
            vec![
                vec![sym("h"), sym("i64")],
                vec![sym("i"), sym("i64")],
                vec![sym("dl"), sym("i64")],
                vec![sym("act"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("hp"), sym("ptr"), vec![sym("i64->ptr"), sym("h")]],
                    vec![sym("j"), sym("i64"), sym("i")]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("j"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("p"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("j"), 1], 1]],
                            vec![
                                sym("pdl"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), sym("hp"), vec![sym("shl"), sym("p"), 1], 8, 16]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<="), sym("pdl"), sym("dl")], vec![sym("break")]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("pact"),
                                    sym("i64"),
                                    vec![sym("loadx"), sym("i64"), sym("hp"), vec![sym("shl"), sym("p"), 1], 8, 24]
                                ]
                            ],
                            vec![sym("storex"), sym("i64"), sym("hp"), vec![sym("shl"), sym("j"), 1], 8, 16, sym("pdl")],
                            vec![sym("storex"), sym("i64"), sym("hp"), vec![sym("shl"), sym("j"), 1], 8, 24, sym("pact")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pact")], 136, sym("j")]
                        ],
                        vec![sym("set!"), sym("j"), sym("p")]
                    ]
                ],
                vec![sym("storex"), sym("i64"), sym("hp"), vec![sym("shl"), sym("j"), 1], 8, 16, sym("dl")],
                vec![sym("storex"), sym("i64"), sym("hp"), vec![sym("shl"), sym("j"), 1], 8, 24, sym("act")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 136, sym("j")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_theap_down",
            vec![
                vec![sym("h"), sym("i64")],
                vec![sym("i"), sym("i64")],
                vec![sym("dl"), sym("i64")],
                vec![sym("act"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("hp"), sym("ptr"), vec![sym("i64->ptr"), sym("h")]],
                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 0]],
                    vec![sym("j"), sym("i64"), sym("i")]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![vec![sym("c"), sym("i64"), vec![sym("+"), vec![sym("shl"), sym("j"), 1], 1]]],
                        vec![sym("if"), vec![sym(">="), sym("c"), sym("n")], vec![sym("break")]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("cdl"),
                                    sym("i64"),
                                    vec![sym("loadx"), sym("i64"), sym("hp"), vec![sym("shl"), sym("c"), 1], 8, 16]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("+"), sym("c"), 1], sym("n")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("c2dl"),
                                            sym("i64"),
                                            vec![sym("loadx"), sym("i64"), sym("hp"), vec![sym("shl"), vec![sym("+"), sym("c"), 1], 1], 8, 16]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("c2dl"), sym("cdl")],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]],
                                            vec![sym("set!"), sym("cdl"), sym("c2dl")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym(">="), sym("cdl"), sym("dl")], vec![sym("break")]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cact"),
                                        sym("i64"),
                                        vec![sym("loadx"), sym("i64"), sym("hp"), vec![sym("shl"), sym("c"), 1], 8, 24]
                                    ]
                                ],
                                vec![sym("storex"), sym("i64"), sym("hp"), vec![sym("shl"), sym("j"), 1], 8, 16, sym("cdl")],
                                vec![sym("storex"), sym("i64"), sym("hp"), vec![sym("shl"), sym("j"), 1], 8, 24, sym("cact")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cact")], 136, sym("j")]
                            ],
                            vec![sym("set!"), sym("j"), sym("c")]
                        ]
                    ]
                ],
                vec![sym("storex"), sym("i64"), sym("hp"), vec![sym("shl"), sym("j"), 1], 8, 16, sym("dl")],
                vec![sym("storex"), sym("i64"), sym("hp"), vec![sym("shl"), sym("j"), 1], 8, 24, sym("act")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 136, sym("j")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_theap_delete",
            vec![vec![sym("h"), sym("i64")], vec![sym("i"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("hp"), sym("ptr"), vec![sym("i64->ptr"), sym("h")]],
                    vec![sym("last"), sym("i64"), vec![sym("-"), vec![sym("load"), sym("i64"), sym("hp"), 0], 1]]
                ],
                vec![sym("store"), sym("i64"), sym("hp"), 0, sym("last")],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("i"), sym("last")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ldl"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), sym("hp"), vec![sym("shl"), sym("last"), 1], 8, 16]
                            ],
                            vec![
                                sym("lact"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), sym("hp"), vec![sym("shl"), sym("last"), 1], 8, 24]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("i"), 0],
                                vec![
                                    sym("<"),
                                    sym("ldl"),
                                    vec![
                                        sym("loadx"),
                                        sym("i64"),
                                        sym("hp"),
                                        vec![sym("shl"), vec![sym("shr"), vec![sym("-"), sym("i"), 1], 1], 1],
                                        8,
                                        16
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_theap_up", sym("h"), sym("i"), sym("ldl"), sym("lact")],
                            vec![sym("call-void"), "rt_acr_theap_down", sym("h"), sym("i"), sym("ldl"), sym("lact")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_timer_insert_locked",
            vec![vec![sym("w"), sym("i64")], vec![sym("act"), sym("i64")], vec![sym("dl"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 24]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("h"), 0],
                        vec![
                            sym(">="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 0],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 8]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("ocap"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("h"), 0],
                                    0,
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 8]
                                ]
                            ],
                            vec![sym("obytes"), sym("i64"), vec![sym("+"), vec![sym("shl"), sym("ocap"), 4], 16]],
                            vec![
                                sym("nbytes"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("=="), sym("h"), 0], 4096, vec![sym("shl"), sym("obytes"), 1]]
                            ],
                            vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, 34, -1, 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("h"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), sym("m")],
                                    vec![sym("i64->ptr"), sym("h")],
                                    vec![
                                        sym("+"),
                                        vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 0], 4],
                                        16
                                    ]
                                ],
                                vec![sym("sys-void"), sym("munmap"), sym("h"), sym("obytes")]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("m")],
                            8,
                            vec![sym("-"), vec![sym("shr"), sym("nbytes"), 4], 1]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 24, sym("m")],
                        vec![sym("set!"), sym("h"), sym("m")]
                    ]
                ],
                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 208, 1],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 144, 1],
                vec![
                    sym("let"),
                    vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 0]]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 0, vec![sym("+"), sym("n"), 1]],
                    vec![sym("call-void"), "rt_acr_theap_up", sym("h"), sym("n"), sym("dl"), sym("act")]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_timer_update_locked",
            vec![vec![sym("w"), sym("i64")], vec![sym("act"), sym("i64")], vec![sym("dl"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 24]],
                    vec![sym("i"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 136]],
                    vec![
                        sym("old"),
                        sym("i64"),
                        vec![
                            sym("loadx"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("h")],
                            vec![sym("shl"), sym("i"), 1],
                            8,
                            16
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("dl"), sym("old")],
                    vec![sym("call-void"), "rt_acr_theap_up", sym("h"), sym("i"), sym("dl"), sym("act")],
                    vec![sym("call-void"), "rt_acr_theap_down", sym("h"), sym("i"), sym("dl"), sym("act")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_timer_remove_locked",
            vec![vec![sym("w"), sym("i64")], vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 144], 0],
                vec![sym("ret")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 24]],
                    vec![sym("i"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 136]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("h"), 0],
                        vec![sym("u>="), sym("i"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("h")], 0]],
                        vec![
                            sym("!="),
                            vec![
                                sym("loadx"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("h")],
                                vec![sym("shl"), sym("i"), 1],
                                8,
                                24
                            ],
                            sym("act")
                        ]
                    ],
                    vec![sym("progn"), vec![sym("sys-void"), sym("exit_group"), 125], vec![sym("ret")]]
                ],
                vec![sym("call-void"), "rt_acr_theap_delete", sym("h"), sym("i")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 144, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 136, 0],
                vec![sym("call-void"), "rt_acr_desc_release", sym("act")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_runq_dec_locked",
            vec![vec![sym("w"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("l"),
                        sym("i64"),
                        vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 152], sym("n")]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 152, sym("l")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("l"), 0],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("w")],
                        160,
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 160], 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_pop_ready",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]],
                    vec![sym("sim"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sim"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), sym("wp"), 80]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("act"), 0],
                            vec![sym("store"), sym("i64"), sym("wp"), 80, 0],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("act"), vec![sym("load"), sym("i64"), sym("wp"), 8]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("act"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 56]]],
                                        vec![sym("store"), sym("i64"), sym("wp"), 8, sym("nxt")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            sym("wp"),
                                            152,
                                            vec![sym("-"), vec![sym("load"), sym("i64"), sym("wp"), 152], 1]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("load"), sym("i64"), sym("wp"), 152], 0],
                                            vec![
                                                sym("store-rel"),
                                                sym("i64"),
                                                sym("wp"),
                                                160,
                                                vec![sym("+"), vec![sym("load"), sym("i64"), sym("wp"), 160], 1]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("=="), sym("nxt"), 0], vec![sym("store"), sym("i64"), sym("wp"), 16, 0]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("act"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 56, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 1]
                            ]
                        ],
                        vec![sym("ret"), sym("act")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("rn"), sym("i64"), vec![sym("load"), sym("i64"), sym("wp"), 80]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("rn"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), sym("wp"), 80, 0],
                            vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rn")]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("head"), sym("i64"), vec![sym("load"), sym("i64"), sym("wp"), 8]]],
                    vec![sym("if"), vec![sym("=="), sym("head"), 0], vec![sym("ret"), 0]],
                    vec![
                        sym("let"),
                        vec![vec![sym("qlen"), sym("i64"), 0], vec![sym("cur"), sym("i64"), sym("head")]],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("cur"), 0],
                            vec![sym("set!"), sym("qlen"), vec![sym("+"), sym("qlen"), 1]],
                            vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 56]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("pick"), sym("i64"), vec![sym("urem"), vec![sym("call"), "rt_acr_sim_rand"], sym("qlen")]],
                                vec![sym("prev"), sym("i64"), 0]
                            ],
                            vec![sym("set!"), sym("cur"), sym("head")],
                            vec![
                                sym("while"),
                                vec![sym(">"), sym("pick"), 0],
                                vec![sym("set!"), sym("prev"), sym("cur")],
                                vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 56]],
                                vec![sym("set!"), sym("pick"), vec![sym("-"), sym("pick"), 1]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 56]]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("prev"), 0],
                                    vec![sym("store"), sym("i64"), sym("wp"), 8, sym("nxt")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 56, sym("nxt")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("wp"),
                                    152,
                                    vec![sym("-"), vec![sym("load"), sym("i64"), sym("wp"), 152], 1]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("wp"), 152], 0],
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        sym("wp"),
                                        160,
                                        vec![sym("+"), vec![sym("load"), sym("i64"), sym("wp"), 160], 1]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("wp"), 16], sym("cur")],
                                    vec![sym("store"), sym("i64"), sym("wp"), 16, sym("prev")]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 56, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16, 1],
                                vec![sym("ret"), sym("cur")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_wake_sleeping_peer",
            vec![vec![sym("skip_w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_steal_enabled"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("ql"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("skip_w")], 152]
                    ]
                ],
                vec![sym("if"), vec![sym("<="), sym("ql"), 0], vec![sym("ret")]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("ql"), 2],
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("ql"), 256],
                            vec![sym("!="), vec![sym("and"), sym("ql"), 255], 0]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("fence")],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                    0
                                ],
                                0
                            ],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            vec![sym("tailcall"), "rt_acr_signal_sleeping_peer", sym("skip_w")]
        ],
        vec![
            sym("routine"),
            "rt_acr_wake_sleeping_peer_io",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_steal_enabled"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("ql"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 152]]],
                vec![sym("if"), vec![sym("<="), sym("ql"), 0], vec![sym("ret")]],
                vec![sym("fence")],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                            0
                        ],
                        0
                    ],
                    vec![sym("tailcall"), "rt_acr_signal_sleeping_peer", sym("w")]
                ],
                vec![sym("if"), vec![sym("<="), sym("ql"), 1], vec![sym("ret")]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("ep"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 160]],
                    vec![
                        sym("slot"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48], 124120]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("ep"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0]],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0, sym("ep")],
                        vec![sym("ret")]
                    ]
                ]
            ],
            vec![sym("tailcall"), "rt_acr_wake_sleeping_peer", sym("w")]
        ],
        vec![
            sym("routine"),
            "rt_acr_signal_sleeping_peer",
            vec![vec![sym("skip_w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("nw"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nworkers"]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("<="), sym("nw"), 1], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("warr"),
                            sym("i64"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                                0
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("warr"), 0], vec![sym("ret")]],
                    vec![sym("fence")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("base_id"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("skip_w")], 72]
                            ],
                            vec![sym("k"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), vec![sym("-"), sym("nw"), 1]],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("pid"),
                                        sym("i64"),
                                        vec![sym("urem"), vec![sym("+"), vec![sym("+"), sym("base_id"), 1], sym("k")], sym("nw")]
                                    ],
                                    vec![sym("peer"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("pid"), 192]]],
                                    vec![sym("wk"), sym("i64"), vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("peer")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("wk"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_acr_signal_worker", sym("peer"), sym("wk")],
                                        vec![sym("ret")]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_peer_runnext_locked",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("nw"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nworkers"]], 0]
                    ],
                    vec![
                        sym("warr"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                            0
                        ]
                    ],
                    vec![sym("k"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("nw"), 1], vec![sym("=="), sym("warr"), 0]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("nw")],
                    vec![
                        sym("let"),
                        vec![vec![sym("peer"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("k"), 192]]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("peer"), sym("w")],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_spin_lock", sym("peer")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("rn"),
                                            sym("i64"),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 80]
                                        ]
                                    ],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("peer")],
                                    vec![sym("if"), vec![sym("!="), sym("rn"), 0], vec![sym("ret"), 1]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rn_tag",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("or"),
                    vec![
                        sym("shl"),
                        vec![
                            sym("+"),
                            vec![sym("shl"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144], 7],
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 120]
                        ],
                        1
                    ],
                    1
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_try_steal",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_steal_enabled"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("nw_s"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nworkers"]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("<="), sym("nw_s"), 1], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("wid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72]],
                        vec![
                            sym("warr_s"),
                            sym("i64"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                                0
                            ]
                        ],
                        vec![sym("stc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48]],
                        vec![sym("seen"), sym("i64"), 0],
                        vec![sym("k"), sym("i64"), 0]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("warr_s"), 0], vec![sym("ret"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), vec![sym("-"), sym("nw_s"), 1]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("vid"),
                                    sym("i64"),
                                    vec![sym("urem"), vec![sym("+"), vec![sym("+"), sym("wid"), 1], sym("k")], sym("nw_s")]
                                ],
                                vec![sym("victim"), sym("i64"), vec![sym("+"), sym("warr_s"), vec![sym("*"), sym("vid"), 192]]],
                                vec![
                                    sym("vlen"),
                                    sym("i64"),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 152]
                                ],
                                vec![
                                    sym("vrn_h"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("vlen"), 0],
                                        0,
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 80]
                                    ]
                                ],
                                vec![
                                    sym("snap"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("+"), sym("stc"), 123008], vec![sym("shl"), sym("vid"), 4]]
                                ],
                                vec![sym("go"), sym("i64"), vec![sym("if"), vec![sym(">="), sym("vlen"), 256], 1, 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("vlen"), 0],
                                vec![sym("set!"), sym("seen"), vec![sym("or"), sym("seen"), 1]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 176], 0],
                                vec![sym("set!"), sym("seen"), vec![sym("or"), sym("seen"), 2]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("or"), vec![sym(">"), sym("vlen"), 0], vec![sym("!="), sym("vrn_h"), 0]],
                                    vec![sym("=="), sym("go"), 0]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("tag"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("vlen"), 0],
                                                vec![sym("shl"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 160], 1],
                                                vec![sym("call"), "rt_acr_rn_tag", sym("victim")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("tag"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 0]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 0, sym("tag")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 8, 0],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("vrn_h"), 0],
                                                vec![sym("set!"), sym("seen"), vec![sym("or"), sym("seen"), 2]]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("now"), sym("i64"), vec![sym("call"), "rt_acr_clock_now", sym("stc")]],
                                                vec![sym("t0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 8]]
                                            ],
                                            vec![sym("set!"), sym("seen"), vec![sym("or"), sym("seen"), 1]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("t0"), 0],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("snap")],
                                                    8,
                                                    vec![sym("if"), vec![sym("=="), sym("now"), 0], 1, sym("now")]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("<"), sym("now"), sym("t0")],
                                                        vec![sym(">="), vec![sym("-"), sym("now"), sym("t0")], 200000]
                                                    ],
                                                    vec![sym("set!"), sym("go"), 1]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("go"), 0],
                                    vec![
                                        sym("or"),
                                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 8], 0],
                                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 80], 0]
                                    ],
                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 0], 0]
                                ],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("old_lk"), sym("i64")], vec![sym("got_lk"), sym("b1")]],
                                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 0, 0, 1],
                                    vec![
                                        sym("if"),
                                        sym("got_lk"),
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("cur"), sym("i64"), 0],
                                                vec![sym("prev"), sym("i64"), 0],
                                                vec![
                                                    sym("want"),
                                                    sym("i64"),
                                                    vec![sym("shr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 152], 1]
                                                ],
                                                vec![
                                                    sym("lim"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("want"), 1],
                                                        1,
                                                        vec![sym("if"), vec![sym(">"), sym("want"), 32], 32, sym("want")]
                                                    ]
                                                ],
                                                vec![sym("got"), sym("i64"), 0],
                                                vec![sym("scanned"), sym("i64"), 0],
                                                vec![sym("first"), sym("i64"), 0],
                                                vec![sym("last"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("cur"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 8]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("!="), sym("cur"), 0],
                                                    vec![sym("<"), sym("got"), sym("lim")],
                                                    vec![sym("<"), sym("scanned"), 64]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("vnxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 56]]],
                                                    vec![sym("set!"), sym("scanned"), vec![sym("+"), sym("scanned"), 1]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], 0],
                                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 144], 0]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), sym("prev"), 0],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 8, sym("vnxt")],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 56, sym("vnxt")]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), sym("vnxt"), 0],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 16, sym("prev")]
                                                            ],
                                                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8, sym("wid")],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), sym("first"), 0],
                                                                vec![sym("set!"), sym("first"), sym("cur")],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("last")], 56, sym("cur")]
                                                            ],
                                                            vec![sym("set!"), sym("last"), sym("cur")],
                                                            vec![sym("set!"), sym("got"), vec![sym("+"), sym("got"), 1]]
                                                        ],
                                                        vec![sym("set!"), sym("prev"), sym("cur")]
                                                    ],
                                                    vec![sym("set!"), sym("cur"), sym("vnxt")]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("got"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("call-void"), "rt_acr_runq_dec_locked", sym("victim"), sym("got")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("last")], 56, 0],
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("victim")],
                                                    vec![
                                                        sym("xadd"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), sym("victim")],
                                                        56,
                                                        vec![sym("-"), 0, sym("got")]
                                                    ],
                                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56, sym("got")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 8, 0],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("first")], 16, 1],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("rest"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("first")], 56]
                                                            ]
                                                        ],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("first")], 56, 0],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("rest"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("call-void"), "rt_spin_lock", sym("w")],
                                                                vec![
                                                                    sym("while"),
                                                                    vec![sym("!="), sym("rest"), 0],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![vec![sym("rn"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("rest")], 56]]],
                                                                        vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rest")],
                                                                        vec![sym("set!"), sym("rest"), sym("rn")]
                                                                    ]
                                                                ],
                                                                vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                                                vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("ret"), sym("first")]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("vrn"),
                                                            sym("i64"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 80]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("vrn"), 0],
                                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("vrn")], 16], 0],
                                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("vrn")], 144], 0],
                                                            vec![
                                                                sym("=="),
                                                                vec![sym("call"), "rt_acr_rn_tag", sym("victim")],
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 0]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("let-mv"),
                                                            vec![vec![sym("_old_rn"), sym("i64")], vec![sym("rn_ok"), sym("b1")]],
                                                            vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 80, sym("vrn"), 0],
                                                            vec![
                                                                sym("if"),
                                                                sym("rn_ok"),
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("vrn")], 8, sym("wid")],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("vrn")], 56, 0],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("vrn")], 16, 1],
                                                                    vec![sym("call-void"), "rt_spin_unlock", sym("victim")],
                                                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("victim")], 56, -1],
                                                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56, 1],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 8, 0],
                                                                    vec![sym("ret"), sym("vrn")]
                                                                ],
                                                                vec![sym("call-void"), "rt_spin_unlock", sym("victim")]
                                                            ]
                                                        ],
                                                        vec![sym("call-void"), "rt_spin_unlock", sym("victim")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 168, sym("seen")],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_claim_worker_wake_ex",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("wp"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]],
                    vec![sym("sf"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("wp"), 176]]
                ],
                vec![sym("if"), vec![sym("=="), sym("sf"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sf"), 1],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("_old"), sym("i64")], vec![sym("claimed"), sym("b1")]],
                        vec![sym("cas"), sym("i64"), sym("wp"), 176, 1, 0],
                        vec![
                            sym("if"),
                            sym("claimed"),
                            vec![sym("progn"), vec![sym("xadd"), sym("i64"), sym("wp"), 32, 1], vec![sym("ret"), 1]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sf"), 2],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("_old2"), sym("i64")], vec![sym("claimed2"), sym("b1")]],
                        vec![sym("cas"), sym("i64"), sym("wp"), 176, 2, 0],
                        vec![
                            sym("if"),
                            sym("claimed2"),
                            vec![sym("progn"), vec![sym("xadd"), sym("i64"), sym("wp"), 32, 1], vec![sym("ret"), 2]]
                        ]
                    ]
                ]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_acr_claim_worker_wake",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("k"), sym("i64"), vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]],
                vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("k"), 0], 1, 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_shard_has_waiters",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("shs"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("shs"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("wid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72]],
                        vec![
                            sym("nsh"),
                            sym("i64"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nwshards"]],
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("wid"), 0], vec![sym(">="), sym("wid"), sym("nsh")]],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sh"), sym("i64"), vec![sym("+"), sym("shs"), vec![sym("shl"), sym("wid"), 7]]]],
                        vec![
                            sym("ret"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym(">"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 32], 0],
                                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 48], 0]
                                ],
                                1,
                                0
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_kick_worker",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("shs"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("shs"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("wid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72]],
                        vec![
                            sym("nsh"),
                            sym("i64"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nwshards"]],
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("wid"), 0], vec![sym(">="), sym("wid"), sym("nsh")]],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("evfd"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("shs"), vec![sym("shl"), sym("wid"), 7]]],
                                    16
                                ]
                            ],
                            vec![sym("one"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("evfd"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("one")], 0, 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("write"), sym("evfd"), sym("one"), 8]]],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), sym("rc"), -4],
                                        vec![sym("set!"), sym("rc"), vec![sym("sys"), sym("write"), sym("evfd"), sym("one"), 8]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_signal_worker",
            vec![vec![sym("w"), sym("i64")], vec![sym("kind"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("kind"), 1],
                vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("w"), 32], 129, 1, 0, 0, 0],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("kind"), 2],
                    vec![sym("call-void"), "rt_acr_reactor_kick_worker", sym("w")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_wake_local_io",
            vec![
                vec![sym("w"), sym("i64")],
                vec![sym("wid"), sym("i64")],
                vec![sym("act"), sym("i64")],
                vec![sym("waiter"), sym("i64")],
                vec![sym("take"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_spin_lock", sym("w")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8], sym("wid")],
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16], 5]
                ],
                vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("w")], vec![sym("ret"), 0]]
            ],
            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("waiter")], 56, 1],
            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 216, 1],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), sym("act")],
                16,
                vec![sym("if"), vec![sym("!="), sym("take"), 0], 1, 0]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("take"), 0],
                vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")]
            ],
            vec![sym("call-void"), "rt_spin_unlock", sym("w")],
            vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("take"), 0], 2, 1]]
        ],
        vec![
            sym("routine"),
            "rt_acr_wake_batch_on_worker",
            vec![
                vec![sym("w"), sym("i64")],
                vec![sym("wlist"), sym("i64")],
                vec![sym("take_first"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("warr"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                            0
                        ]
                    ],
                    vec![sym("wid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72]],
                    vec![sym("first_act"), sym("i64"), 0],
                    vec![sym("pushed_w"), sym("i64"), 0],
                    vec![sym("cur"), sym("i64"), sym("wlist")],
                    vec![sym("rest_head"), sym("i64"), 0],
                    vec![sym("rest_tail"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("w")],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 40]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("act"), 0],
                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8], sym("wid")],
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16], 5]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("take"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("=="), sym("first_act"), 0], vec![sym("!="), sym("take_first"), 0]],
                                            1,
                                            0
                                        ]
                                    ]
                                ],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 56, 1],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 216, 1],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, sym("take")],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("take"), 0],
                                    vec![sym("set!"), sym("first_act"), sym("act")],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                        vec![sym("set!"), sym("pushed_w"), 1]
                                    ]
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, 0],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("rest_tail"), 0],
                                    vec![sym("set!"), sym("rest_head"), sym("cur")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rest_tail")], 0, sym("cur")]
                                ],
                                vec![sym("set!"), sym("rest_tail"), sym("cur")]
                            ]
                        ],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                vec![sym("set!"), sym("cur"), sym("rest_head")],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 40]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("act"), 0],
                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8], sym("wid")]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("local"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_acr_wake_local_io",
                                            sym("w"),
                                            sym("wid"),
                                            sym("act"),
                                            sym("cur"),
                                            vec![sym("if"), vec![sym("=="), sym("first_act"), 0], sym("take_first"), 0]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("local"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("local"), 2],
                                            vec![sym("set!"), sym("first_act"), sym("act")],
                                            vec![sym("set!"), sym("pushed_w"), 1]
                                        ],
                                        vec![sym("set!"), sym("cur"), sym("nxt")],
                                        vec![sym("continue")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("act"), 0],
                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 208, 1]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, 0],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 56, 1],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("act"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]]],
                                vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 216, 1],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("widx"),
                                            sym("i64"),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("widx"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                            vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 216], 129, 1, 0, 0, 0]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("ow"), sym("i64"), 0],
                                                vec![sym("taken"), sym("i64"), 0],
                                                vec![sym("need_wake"), sym("i64"), 0],
                                                vec![sym("wake_peer"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("=="), 1, 1],
                                                vec![sym("set!"), sym("ow"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("widx"), 192]]],
                                                vec![sym("call-void"), "rt_spin_lock", sym("ow")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("widx2"),
                                                            sym("i64"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("widx2"), sym("widx")],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16], 5],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![
                                                                            sym("and"),
                                                                            vec![sym("!="), sym("ow"), sym("w")],
                                                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 144], 0]
                                                                        ],
                                                                        vec![
                                                                            sym("progn"),
                                                                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8, sym("wid")],
                                                                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("ow")], 56, -1],
                                                                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56, 1],
                                                                            vec![sym("call-void"), "rt_spin_unlock", sym("ow")],
                                                                            vec![sym("set!"), sym("ow"), sym("w")],
                                                                            vec![sym("call-void"), "rt_spin_lock", sym("ow")]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![
                                                                            sym("and"),
                                                                            vec![sym("=="), sym("ow"), sym("w")],
                                                                            vec![sym("!="), sym("take_first"), 0],
                                                                            vec![sym("=="), sym("first_act"), 0]
                                                                        ],
                                                                        vec![
                                                                            sym("progn"),
                                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 1],
                                                                            vec![sym("set!"), sym("first_act"), sym("act")],
                                                                            vec![sym("set!"), sym("taken"), 1]
                                                                        ],
                                                                        vec![
                                                                            sym("progn"),
                                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 0],
                                                                            vec![sym("call-void"), "rt_acr_runq_push_locked", sym("ow"), sym("act")],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("=="), sym("ow"), sym("w")],
                                                                                vec![sym("set!"), sym("pushed_w"), 1],
                                                                                vec![
                                                                                    sym("progn"),
                                                                                    vec![sym("set!"), sym("wake_peer"), 1],
                                                                                    vec![sym("set!"), sym("need_wake"), vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("ow")]],
                                                                                    vec![
                                                                                        sym("if"),
                                                                                        vec![
                                                                                            sym("and"),
                                                                                            vec![sym("!="), sym("need_wake"), 0],
                                                                                            vec![
                                                                                                sym("=="),
                                                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ow")], 8],
                                                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ow")], 16]
                                                                                            ]
                                                                                        ],
                                                                                        vec![sym("set!"), sym("wake_peer"), 0]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![sym("call-void"), "rt_spin_unlock", sym("ow")],
                                                            vec![sym("break")]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("call-void"), "rt_spin_unlock", sym("ow")],
                                                            vec![sym("set!"), sym("widx"), sym("widx2")],
                                                            vec![sym("if"), vec![sym("<"), sym("widx"), 0], vec![sym("break")]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("need_wake"), 0],
                                                vec![sym("call-void"), "rt_acr_signal_worker", sym("ow"), sym("need_wake")]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("wake_peer"), 0],
                                                vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("ow")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("act"), 0],
                            vec![sym("call-void"), "rt_acr_desc_release", sym("act")]
                        ],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("pushed_w"), 0],
                    vec![sym("call-void"), "rt_acr_wake_sleeping_peer_io", sym("w")]
                ],
                vec![sym("ret"), sym("first_act")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_no_thp_main",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("linux-kernel"),
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 123000]],
                        0,
                        1
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![
                                sym("=="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_opt_sbworker"]], 0],
                                0
                            ],
                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                                vec![
                                    sym("rb"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_base"]],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("re"),
                                    sym("i64"),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_end"]], 0]
                                ],
                                vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                                vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]],
                                vec![sym("as"), sym("i64"), vec![sym("tc-load"), sym("old-alt-start")]],
                                vec![sym("ae"), sym("i64"), vec![sym("tc-load"), sym("old-alt-end")]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("rb"), 0],
                                    vec![sym("=="), sym("rb"), sym("ns")],
                                    vec![sym("u>"), sym("re"), sym("rb")]
                                ],
                                vec![sym("sys-void"), sym("madvise"), sym("rb"), vec![sym("-"), sym("re"), sym("rb")], 15]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("as"), 1], 0],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("sb"), sym("i64"), vec![sym("and"), sym("as"), -2]],
                                        vec![sym("rr"), sym("i64"), vec![sym("-"), sym("ae"), sym("sb")]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("rr"), 0]],
                                        vec![sym("sys-void"), sym("madvise"), sym("os"), sym("rr"), 15]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym("u>"), sym("rr"), 0]],
                                        vec![sym("sys-void"), sym("madvise"), sym("sb"), sym("rr"), 15]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                                    vec![sym("sys-void"), sym("madvise"), sym("os"), vec![sym("-"), sym("oe"), sym("os")], 15]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_ensure_main",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("mp"), sym("i64"), vec![sym("sym-addr"), "acr_main_act"]],
                    vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("mp")], 0]]
                ],
                vec![sym("if"), vec![sym("!="), sym("cur"), 0], vec![sym("ret"), sym("cur")]],
                vec![
                    sym("let"),
                    vec![vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_main_lock"]]],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("mp")], 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                            vec![sym("ret"), sym("cur")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_desc_alloc"]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("act"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                vec![sym("call-void"), "rt_gc_oom"],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]]],
                            vec![sym("store"), sym("i64"), sym("ap"), 0, 1],
                            vec![sym("store"), sym("i64"), sym("ap"), 8, -1],
                            vec![sym("store"), sym("i64"), sym("ap"), 16, 7],
                            vec![sym("store"), sym("i64"), sym("ap"), 32, 0],
                            vec![sym("store-rel"), sym("i64"), sym("ap"), 88, 1],
                            vec![sym("store"), sym("val"), sym("ap"), 104, vec![None]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("tk"), sym("i64"), vec![sym("tc-load"), sym("thread-kind")]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("tk"), 4294967295], 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("nid"),
                                            sym("i64"),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                                        ]
                                    ],
                                    vec![sym("tc-store"), sym("thread-kind"), vec![sym("or"), vec![sym("shl"), sym("nid"), 32], 1]]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_acr_tbl_insert", sym("act")],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mp")], 0, sym("act")],
                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                        vec![sym("call-void"), "rt_acr_no_thp_main"],
                        vec![sym("ret"), sym("act")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_current_actor",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("ret"), sym("act")]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]], 0],
                            0
                        ],
                        vec![
                            sym("and"),
                            vec![sym("!="), vec![sym("tc-load"), sym("thread-kind")], 0],
                            vec![sym("!="), vec![sym("and"), vec![sym("tc-load"), sym("thread-kind")], 4294967295], 1]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_not_actor"]],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("tailcall"), "rt_acr_ensure_main"]
            ]
        ]
    ]
}

/// Return Alien-S v2 routines for message delivery, off-stack reaping, worker scheduling loop,
/// lazy scheduler startup, green-actor entry/catch, and preemption slow path.
// local
fn xa_acr_rt_sched_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_pool_pop",
            vec![vec![sym("w"), sym("i64")], vec![sym("ssz"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_spin_lock", sym("w")],
            vec![
                sym("let"),
                vec![vec![sym("phead"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 128]]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("phead"), 0],
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("phead"), 122960]], 0],
                            sym("ssz")
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("pcnt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 136]]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("w")],
                            128,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("phead"), 122944]], 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("pcnt"), 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 136, vec![sym("-"), sym("pcnt"), 1]]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                        vec![
                            sym("ret"),
                            sym("phead"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("phead"), 122952]], 0],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("phead"), 122968]], 0],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("phead"), 122976]], 0]
                        ]
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_spin_unlock", sym("w")],
            vec![sym("ret"), 0, 0, 0, 0]
        ],
        vec![
            sym("routine"),
            "rt_acr_init_tc",
            vec![
                vec![sym("act"), sym("i64")],
                vec![sym("w"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("rb"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]],
                    vec![sym("stk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40]],
                    vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48]],
                    vec![
                        sym("slab_on"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                            0
                        ]
                    ],
                    vec![
                        sym("top"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("slab_on"), 0],
                            sym("tc"),
                            vec![sym("+"), vec![sym("+"), sym("stk"), sym("ssz")], 2560]
                        ]
                    ],
                    vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tc")]],
                    vec![
                        sym("nsz"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                            0
                        ]
                    ],
                    vec![
                        sym("guard_off"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_guard_bytes"]],
                            0
                        ]
                    ],
                    vec![
                        sym("nid"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63392]], 0, 0],
                vec![sym("store"), sym("i64"), sym("tp"), 0, sym("tc")],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("tp"),
                    8,
                    vec![
                        sym("or"),
                        vec![sym("shl"), sym("nid"), 32],
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0], 4294967295]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("tp"), 16, sym("ns")],
                vec![sym("store"), sym("i64"), sym("tp"), 24, vec![sym("+"), sym("ns"), sym("nsz")]],
                vec![sym("store"), sym("i64"), sym("tp"), 32, sym("nsz")],
                vec![sym("store"), sym("i64"), sym("tp"), 80, sym("nsz")],
                vec![sym("store"), sym("i64"), sym("tp"), 120, sym("rb")],
                vec![sym("store"), sym("i64"), sym("tp"), 136, 512],
                vec![sym("store"), sym("val"), sym("tp"), 232, vec![None]],
                vec![sym("store"), sym("val"), sym("tp"), 240, vec![None]],
                vec![sym("store"), sym("val"), sym("tp"), 248, vec![None]],
                vec![sym("store"), sym("val"), sym("tp"), 256, vec![None]],
                vec![sym("store"), sym("i64"), sym("tp"), 272, 1],
                vec![sym("store"), sym("i64"), sym("tp"), 504, vec![sym("+"), sym("stk"), sym("guard_off")]],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122880]],
                    0,
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slice_budget"]],
                        0
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]],
                    0,
                    sym("act")
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]],
                    0,
                    sym("w")
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122904]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122912]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122920]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122928]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122936]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122944]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122952]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122960]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122968]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122976]], 0, 0],
                vec![
                    sym("ret"),
                    vec![
                        sym("call"),
                        "rt_acr_ctx_init_frame",
                        sym("top"),
                        vec![sym("sym-addr"), "rt_acr_actor_entry"],
                        sym("ns"),
                        vec![sym("+"), sym("ns"), sym("nsz")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_deliver_msg",
            vec![
                vec![sym("act"), sym("i64")],
                vec![sym("payload"), sym("i64")],
                vec![sym("immediate"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]],
                    vec![sym("notify"), sym("i64"), 0],
                    vec![sym("can_direct"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 1], 0],
                    vec![sym("call-void"), "rt_spin_lock", sym("mlk")]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 88], 0],
                    vec![
                        sym("progn"),
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("mlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168]],
                        vec![
                            sym("plen"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 112], 0],
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 224],
                                0
                            ]
                        ],
                        vec![
                            sym("mcap"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_max_mbox"]], 0]
                        ],
                        vec![sym("tot"), sym("i64"), vec![sym("+"), sym("mlen"), sym("plen")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), vec![sym("+"), sym("tot"), 1], sym("mcap")],
                        vec![
                            sym("let"),
                            vec![vec![sym("dlen"), sym("i64"), 0]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("tot"), sym("mcap")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("btc0"),
                                            sym("i64"),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("btc0"), 0],
                                            vec![
                                                sym("!="),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("btc0"), 122960]], 0],
                                                0
                                            ]
                                        ],
                                        vec![sym("set!"), sym("dlen"), 1]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), vec![sym("+"), sym("tot"), sym("dlen")], sym("mcap")],
                                vec![
                                    sym("progn"),
                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0],
                                    vec![sym("ret"), -1]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("immediate"), 1],
                            vec![sym("=="), sym("mlen"), 0],
                            vec![sym("=="), sym("plen"), 0],
                            vec![sym(">"), sym("mcap"), 1],
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16], 4],
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 144], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128], -2]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("cur_tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                vec![
                                    sym("cur_act"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122888]], 0]
                                ],
                                vec![
                                    sym("cur_w"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122896]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("cur_act"), 0],
                                    vec![sym("!="), sym("cur_w"), 0],
                                    vec![
                                        sym("=="),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8],
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 72]
                                    ],
                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 80], 0],
                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 8], 0],
                                    vec![
                                        sym("=="),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_seed"]], 0],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("btc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("btc"), 0],
                                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24], 0],
                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248], 0],
                                            vec![
                                                sym("=="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("btc"), 122960]], 0],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 0],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("btc"), 122960]],
                                                0,
                                                vec![sym("xor"), sym("payload"), 3]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("old_rn"),
                                                        sym("i64"),
                                                        vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 80, sym("act")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("old_rn"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("call-void"), "rt_spin_lock", sym("cur_w")],
                                                        vec![sym("call-void"), "rt_acr_runq_push_locked", sym("cur_w"), sym("old_rn")],
                                                        vec![sym("call-void"), "rt_spin_unlock", sym("cur_w")]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("wake_i"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![
                                                                    sym("=="),
                                                                    vec![
                                                                        sym("load-acq"),
                                                                        sym("i64"),
                                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_nappers"]],
                                                                        0
                                                                    ],
                                                                    0
                                                                ],
                                                                vec![
                                                                    sym("!="),
                                                                    vec![
                                                                        sym("load-acq"),
                                                                        sym("i64"),
                                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                                                        0
                                                                    ],
                                                                    0
                                                                ]
                                                            ],
                                                            1,
                                                            0
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("wake_i"), 0],
                                                    vec![sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]
                                                ],
                                                vec![sym("ret"), 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("immediate"), 1], vec![sym("=="), sym("mlen"), 0]],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("act")],
                                200,
                                vec![sym("xor"), sym("payload"), 3]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("=="), sym("plen"), 0], vec![sym(">"), sym("mcap"), 1]],
                                vec![sym("set!"), sym("can_direct"), 1]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("tl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 80]],
                                vec![sym("msg"), sym("i64"), sym("payload")],
                                vec![sym("append_node"), sym("i64"), 1]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("immediate"), 1],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("wi"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("!="), sym("tl"), 0],
                                                    vec![
                                                        sym("!="),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], 16],
                                                            vec![sym("shl"), 1, 59]
                                                        ],
                                                        0
                                                    ]
                                                ],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], 32],
                                                256
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("wi"), 256],
                                        vec![
                                            sym("progn"),
                                            vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], sym("wi"), 8, 40, sym("payload")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], 32, vec![sym("+"), sym("wi"), 1]],
                                            vec![sym("set!"), sym("append_node"), 0]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("msg"), vec![sym("call"), "rt_w2p_msg_alloc", 0]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("msg"), 0],
                                                vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("mlk")], vec![sym("ret"), -2]]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 16, vec![sym("shl"), 1, 59]],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 24, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 32, 1],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 40, sym("payload")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("immediate"), 2],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("c0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("payload")], 0]],
                                            vec![sym("c1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("payload")], 8]],
                                            vec![
                                                sym("wi"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("!="), sym("tl"), 0],
                                                        vec![
                                                            sym("!="),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], 16],
                                                                vec![sym("shl"), 1, 59]
                                                            ],
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], 32],
                                                    256
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<="), sym("wi"), 253],
                                            vec![
                                                sym("progn"),
                                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], sym("wi"), 8, 40, 4],
                                                vec![
                                                    sym("storex"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("tl")],
                                                    vec![sym("+"), sym("wi"), 1],
                                                    8,
                                                    40,
                                                    sym("c0")
                                                ],
                                                vec![
                                                    sym("storex"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("tl")],
                                                    vec![sym("+"), sym("wi"), 2],
                                                    8,
                                                    40,
                                                    sym("c1")
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], 32, vec![sym("+"), sym("wi"), 3]],
                                                vec![sym("set!"), sym("append_node"), 0]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("msg"), vec![sym("call"), "rt_w2p_msg_alloc", 0]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("msg"), 0],
                                                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("mlk")], vec![sym("ret"), -2]]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 16, vec![sym("shl"), 1, 59]],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 24, 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 32, 3],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 40, 4],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 48, sym("c0")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 56, sym("c1")]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("append_node"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 0, 0],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("tl"), 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 72, sym("msg")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], 0, sym("msg")]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 80, sym("msg")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("notify"), vec![sym("if"), vec![sym("=="), sym("mlen"), 0], 1, 0]],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("act")],
                        168,
                        vec![sym("+"), sym("mlen"), 1]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8], 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("notify"), 0],
                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 152, 1]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("notify"), 0],
                                vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 120], 0]
                            ],
                            vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 152], 129, 1, 0, 0, 0]
                        ],
                        vec![sym("ret"), 1]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16], 4],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("mlk")], vec![sym("ret"), 1]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("widx"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8]
                        ],
                        vec![
                            sym("warr"),
                            sym("i64"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                                0
                            ]
                        ],
                        vec![sym("cur_tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                        vec![
                            sym("cur_act"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122888]], 0]
                        ],
                        vec![
                            sym("cur_w"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122896]], 0]
                        ],
                        vec![sym("w"), sym("i64"), 0],
                        vec![sym("need_wake"), sym("i64"), 0],
                        vec![sym("wake_peer"), sym("i64"), 0],
                        vec![sym("wake_idle"), sym("i64"), 0],
                        vec![sym("handoff"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("cur_act"), 0],
                            vec![sym("!="), sym("cur_w"), 0],
                            vec![sym("=="), sym("widx"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 72]],
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 144], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128], -2],
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 80], 0],
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 8], 0],
                            vec![
                                sym("=="),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_seed"]], 0],
                                0
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 0],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("can_direct"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("btc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("btc"), 0],
                                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24], 0],
                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248], 0],
                                            vec![
                                                sym("=="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("btc"), 122960]], 0],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("btc"), 122960]],
                                                0,
                                                vec![sym("xor"), sym("payload"), 3]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 200, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168, 0]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 56, 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("old_rn"),
                                        sym("i64"),
                                        vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 80, sym("act")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("old_rn"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_spin_lock", sym("cur_w")],
                                        vec![sym("call-void"), "rt_acr_runq_push_locked", sym("cur_w"), sym("old_rn")],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("cur_w")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("wake_i"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![
                                                    sym("=="),
                                                    vec![
                                                        sym("load-acq"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_nappers"]],
                                                        0
                                                    ],
                                                    0
                                                ],
                                                vec![
                                                    sym("!="),
                                                    vec![
                                                        sym("load-acq"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                                        0
                                                    ],
                                                    0
                                                ]
                                            ],
                                            1,
                                            0
                                        ]
                                    ]
                                ],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("wake_i"), 0],
                                    vec![sym("call-void"), "rt_acr_signal_sleeping_peer", sym("cur_w")]
                                ],
                                vec![sym("ret"), 1]
                            ]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![sym("set!"), sym("w"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("widx"), 192]]],
                        vec![sym("call-void"), "rt_spin_lock", sym("w")],
                        vec![
                            sym("let"),
                            vec![vec![sym("widx2"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("widx2"), sym("widx")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("timed"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("or"),
                                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 144], 0],
                                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128], -2]
                                                ],
                                                1,
                                                0
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("timed"), 0],
                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16], 4]
                                        ],
                                        vec![sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16], 4],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 0],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("!="), sym("can_direct"), 0], vec![sym("=="), sym("timed"), 0]],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("btc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("btc"), 0],
                                                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24], 0],
                                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248], 0],
                                                            vec![
                                                                sym("=="),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("btc"), 122960]], 0],
                                                                0
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("store"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), sym("btc"), 122960]],
                                                                0,
                                                                vec![sym("xor"), sym("payload"), 3]
                                                            ],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 200, 0],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168, 0]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("!="), sym("cur_act"), 0],
                                                    vec![sym("!="), sym("cur_w"), 0],
                                                    vec![sym("=="), sym("timed"), 0],
                                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 80], 0],
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_seed"]], 0],
                                                        0
                                                    ]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("w"), sym("cur_w")],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("store-rel"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), sym("act")],
                                                                8,
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 72]
                                                            ],
                                                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56, -1],
                                                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 56, 1],
                                                            vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                                            vec![sym("set!"), sym("w"), sym("cur_w")],
                                                            vec![sym("call-void"), "rt_spin_lock", sym("w")]
                                                        ]
                                                    ],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 56, 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("old_next"),
                                                                sym("i64"),
                                                                vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, sym("act")]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("old_next"), 0],
                                                            vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("old_next")]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8], 0],
                                                        vec![sym("set!"), sym("wake_peer"), 1],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![
                                                                    sym("!="),
                                                                    vec![
                                                                        sym("load-acq"),
                                                                        sym("i64"),
                                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                                                        0
                                                                    ],
                                                                    0
                                                                ],
                                                                vec![
                                                                    sym("=="),
                                                                    vec![
                                                                        sym("load-acq"),
                                                                        sym("i64"),
                                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_nappers"]],
                                                                        0
                                                                    ],
                                                                    0
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("wake_idle"), 1]
                                                        ]
                                                    ],
                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, 0],
                                                    vec![sym("set!"), sym("handoff"), 1]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("nwk"),
                                                                sym("i64"),
                                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nworkers"]], 0]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("=="), sym("w"), sym("cur_w")],
                                                                vec![sym("!="), sym("cur_act"), 0],
                                                                vec![sym(">"), sym("nwk"), 1],
                                                                vec![sym("=="), sym("timed"), 0]
                                                            ],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![
                                                                        sym("cidx"),
                                                                        sym("i64"),
                                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 72]
                                                                    ],
                                                                    vec![
                                                                        sym("oidx"),
                                                                        sym("i64"),
                                                                        vec![
                                                                            sym("urem"),
                                                                            vec![
                                                                                sym("+"),
                                                                                vec![sym("+"), sym("cidx"), 1],
                                                                                vec![
                                                                                    sym("urem"),
                                                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0],
                                                                                    vec![sym("-"), sym("nwk"), 1]
                                                                                ]
                                                                            ],
                                                                            sym("nwk")
                                                                        ]
                                                                    ],
                                                                    vec![sym("ow"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("oidx"), 192]]]
                                                                ],
                                                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8, sym("oidx")],
                                                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56, -1],
                                                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("ow")], 56, 1],
                                                                vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                                                vec![sym("set!"), sym("w"), sym("ow")],
                                                                vec![sym("call-void"), "rt_spin_lock", sym("w")]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("!="),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8],
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]
                                                        ],
                                                        vec![sym("set!"), sym("wake_peer"), 1]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("w"), sym("cur_w")],
                                                        vec![sym("set!"), sym("need_wake"), vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("handoff"), 0],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("w")]
                                    ],
                                    vec![sym("break")]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                    vec![sym("set!"), sym("widx"), sym("widx2")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("need_wake"), 0],
                        vec![sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), sym("wake_peer"), 0],
                            vec![sym("and"), vec![sym("=="), sym("handoff"), 0], vec![sym("=="), sym("need_wake"), 0]]
                        ],
                        vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("wake_idle"), 0],
                        vec![sym("call-void"), "rt_acr_signal_sleeping_peer", sym("w")]
                    ],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_finish_handoff",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("w"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896]],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("w"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("prev"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 96]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("prev"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 96, 0],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 64, 0]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_try_recv_handoff",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("w"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]], 0]
                    ],
                    vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("w"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("mlk")], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("streak"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 120]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym(">="), sym("streak"), 64],
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80], 0],
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                            vec![
                                sym(">"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]], 0],
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_cache"]], 0]
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("next"), sym("i64"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("next"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("next")], 24], 0],
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("next")], 32], 0]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, sym("next")],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("ntc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("next")], 32]]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 122896]],
                                0,
                                sym("w")
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("act")],
                                120,
                                vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 120], 1]
                            ],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 4],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("next")], 16, 1],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 122912]], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 122928]], 0, 0],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("next")], 192], 2],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 122880]], 0, 0]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 88, sym("next")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 96, sym("act")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("w")],
                                120,
                                vec![sym("+"), sym("streak"), 1]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_acr_ctx_switch",
                                vec![sym("+"), sym("act"), 24],
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("next")], 24],
                                sym("ntc")
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("w2"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("w2"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("prev"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w2")], 96]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("prev"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w2")], 96, 0],
                                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 64, 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_decode_local_down",
            vec![vec![sym("word"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("lid"), sym("i64"), vec![sym("shr"), sym("word"), 4]],
                    vec![sym("err_bit"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("word"), 3], 1]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 16]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0, 4168],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 8, sym("lid")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("pid_val"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]],
                        vec![
                            sym("dn_w"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sym_down"]], 0]
                        ],
                        vec![
                            sym("rsn_addr"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("err_bit"), 0],
                                vec![sym("sym-addr"), "acr_sym_normal"],
                                vec![sym("sym-addr"), "acr_sym_error"]
                            ]
                        ],
                        vec![sym("rsn_w"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("dn_w"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("dn_w"),
                                vec![
                                    sym("val->i64"),
                                    vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_down"]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("dn_w"), 7], 3],
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sym_down"]],
                                    0,
                                    sym("dn_w")
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("rsn_w"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("rsn_addr")], 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("rsn_w"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("rsn_w"),
                                vec![
                                    sym("val->i64"),
                                    vec![
                                        sym("call"),
                                        "rt_b_string_to_symbol",
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("err_bit"), 0],
                                            vec![sym("data"), "acr_d_sym_normal"],
                                            vec![sym("data"), "acr_d_sym_error"]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("rsn_w"), 7], 3],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("rsn_addr")], 0, sym("rsn_w")]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("tail1"),
                                sym("val"),
                                vec![sym("call"), "rt_b_cons", vec![sym("i64->val"), sym("rsn_w")], vec![None]]
                            ],
                            vec![sym("tail2"), sym("val"), vec![sym("call"), "rt_b_cons", sym("pid_val"), sym("tail1")]]
                        ],
                        vec![sym("ret"), vec![sym("call"), "rt_b_cons", vec![sym("i64->val"), sym("dn_w")], sym("tail2")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_deliver_local_down",
            vec![
                vec![sym("w"), sym("i64")],
                vec![sym("wid"), sym("i64")],
                vec![sym("raw_pid"), sym("i64")],
                vec![sym("is_err"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cached"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104]],
                    vec![
                        sym("borrowed"),
                        sym("b1"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("cached"), 0],
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112], sym("wid")],
                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cached")], 88], 0]
                        ]
                    ],
                    vec![
                        sym("wact"),
                        sym("i64"),
                        vec![sym("if"), sym("borrowed"), sym("cached"), vec![sym("call"), "rt_acr_tbl_lookup", sym("wid")]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("wact"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("wact")], 88], 0],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("shr"), sym("raw_pid"), 32], 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("packed"),
                                            sym("i64"),
                                            vec![
                                                sym("or"),
                                                vec![sym("shl"), sym("raw_pid"), 4],
                                                vec![sym("or"), vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 0, 8], 2]
                                            ]
                                        ]
                                    ],
                                    vec![sym("call"), "rt_acr_deliver_msg", sym("wact"), sym("packed"), 1]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("enc"), sym("i64"), vec![sym("call"), "rt_w2p_msg_alloc", 0]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("enc"), 0],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("enc"), 24]]],
                                                vec![
                                                    sym("msg"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("val->i64"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("is_err"), 0],
                                                            vec![sym("data"), "acr_d_down_normal"],
                                                            vec![sym("data"), "acr_d_down_error"]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("memcpy"), sym("p"), vec![sym("i64->ptr"), sym("msg")], 32],
                                            vec![sym("store"), sym("i64"), sym("p"), 12, sym("raw_pid")],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("is_err"), 0],
                                                vec![sym("store"), sym("i8"), sym("p"), 32, vec![sym("trunc"), sym("i8"), 0]]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("enc")],
                                                16,
                                                vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 33, 32]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), vec![sym("call"), "rt_acr_deliver_msg", sym("wact"), sym("enc"), 0], 0],
                                                vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("not"), sym("borrowed")],
                            vec![sym("call-void"), "rt_acr_desc_release", sym("wact")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reap_actor",
            vec![vec![sym("w"), sym("i64")], vec![sym("act"), sym("i64")], vec![sym("is_err"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40]],
                    vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48]],
                    vec![sym("atc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]],
                    vec![
                        sym("saved_ns"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("atc"), 0],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122968]], 0],
                            0
                        ]
                    ],
                    vec![
                        sym("saved_rb"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("atc"), 0],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122976]], 0],
                            0
                        ]
                    ],
                    vec![
                        sym("pcap"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_pool_cap"]], 0]
                    ],
                    vec![
                        sym("cur_stk_sz"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_stack_bytes"]],
                            0
                        ]
                    ],
                    vec![sym("pooled"), sym("i64"), 0],
                    vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]],
                    vec![sym("mons"), sym("i64"), 0],
                    vec![sym("imon"), sym("i64"), 0],
                    vec![sym("mhead"), sym("i64"), 0],
                    vec![sym("amsg"), sym("i64"), 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24, 0],
                vec![
                    sym("let"),
                    vec![vec![sym("pblk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("pblk"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248, 0],
                            vec![sym("call-void"), "rt_acr_cblk_free", sym("pblk")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32, 0],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 88, 0],
                vec![sym("set!"), sym("mons"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 96]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 96, 0],
                vec![
                    sym("set!"),
                    sym("imon"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 240]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 240, 0],
                vec![
                    sym("set!"),
                    sym("mhead"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 72]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 72, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 80, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 200, 0],
                vec![
                    sym("set!"),
                    sym("amsg"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 112]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 112, 0],
                vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("act")], 104, vec![None]],
                vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48, 0],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("atc"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sc_act"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122944]], 0]
                            ],
                            vec![
                                sym("sc_lid"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122952]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sc_act"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122944]], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122952]], 0, 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("old_wc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("sc_act"), sym("act")],
                                            vec![sym("=="), sym("old_wc"), sym("sc_act")],
                                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sc_act")], 88], 0]
                                        ],
                                        vec![sym("call-void"), "rt_acr_desc_release", sym("sc_act")],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104, sym("sc_act")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112, sym("sc_lid")],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("old_wc"), 0],
                                                vec![sym("call-void"), "rt_acr_desc_release", sym("old_wc")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("atc"), 0],
                    vec![sym("call-void"), "rt_acr_tc_ffi_release", sym("atc")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("atc"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("slab_r"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                                    0
                                ]
                            ],
                            vec![
                                sym("cns"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("slab_r"), 0],
                                    vec![sym("+"), sym("atc"), 123008],
                                    vec![sym("+"), vec![sym("+"), sym("sb"), sym("ssz")], 3456]
                                ]
                            ],
                            vec![
                                sym("bnsz"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("saved_ns"), 0], vec![sym("!="), sym("saved_ns"), sym("cns")]],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("munmap"), sym("saved_ns"), sym("bnsz")],
                                vec![sym("set!"), sym("saved_ns"), 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("saved_rb"), 0],
                                vec![sym("!="), sym("saved_rb"), vec![sym("+"), sym("cns"), sym("bnsz")]]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("munmap"), sym("saved_rb"), 4096],
                                vec![sym("set!"), sym("saved_rb"), 0]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">"), sym("pcap"), 0],
                        vec![sym("!="), sym("sb"), 0],
                        vec![sym("!="), sym("atc"), 0],
                        vec![sym("=="), sym("ssz"), sym("cur_stk_sz")],
                        vec![sym(">"), sym("ssz"), 4096],
                        vec![
                            sym("=="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                                0
                            ],
                            0
                        ],
                        vec![sym("<"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 136], sym("pcap")]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_scrub_tc", sym("atc")],
                        vec![sym("call-void"), "rt_spin_lock", sym("w")],
                        vec![
                            sym("let"),
                            vec![vec![sym("pcnt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 136]]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("pcnt"), sym("pcap")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("phead"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 128]]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122944]],
                                        0,
                                        sym("phead")
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122952]],
                                        0,
                                        sym("sb")
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122960]],
                                        0,
                                        sym("ssz")
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122968]],
                                        0,
                                        sym("saved_ns")
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122976]],
                                        0,
                                        sym("saved_rb")
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 128, sym("atc")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 136, vec![sym("+"), sym("pcnt"), 1]],
                                    vec![sym("set!"), sym("pooled"), 1]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("w")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                                0
                            ],
                            0
                        ],
                        vec![sym("!="), sym("atc"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            sym("atc"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48]],
                                124104
                            ]
                        ],
                        vec![sym("call-void"), "rt_acr_tc_put", sym("atc")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("pooled"), 0],
                    vec![
                        sym("call-void"),
                        "rt_acr_free_actor_region",
                        sym("sb"),
                        sym("atc"),
                        sym("saved_ns"),
                        sym("saved_rb"),
                        sym("ssz")
                    ]
                ],
                vec![sym("call-void"), "rt_acr_tbl_unlink", sym("act")],
                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56, -1],
                vec![
                    sym("xadd"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_live_actors"]],
                    0,
                    -1
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("amsg"), 15],
                    vec![sym("call-void"), "rt_acr_sarg_free", sym("amsg")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("cur"), sym("i64"), sym("mhead")]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("and"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16],
                                        vec![sym("shl"), 1, 57]
                                    ],
                                    0
                                ],
                                vec![sym("call-void"), "rt_acr_mv_drop", sym("cur")],
                                vec![sym("call-void"), "rt_w2p_msg_free", sym("cur")]
                            ],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 176], 0],
                    vec![sym("call-void"), "rt_acr_propagate_links", sym("act"), sym("is_err")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("lid_r"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0], 4294967295]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rwatch_cnt"]], 0],
                            0
                        ],
                        vec![sym("call-void"), "rt_acr_rwatch_on_exit", sym("lid_r"), sym("is_err")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rmon_head"]], 0],
                            0
                        ],
                        vec![sym("call-void"), "rt_acr_rmon_purge_watcher", sym("lid_r")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("!="), sym("imon"), 0], vec![sym("!="), sym("mons"), 0]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("nid"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                            ],
                            vec![
                                sym("lid"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0], 4294967295]
                            ],
                            vec![sym("raw_pid"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("nid"), 32], sym("lid")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("imon"), 0],
                            vec![
                                sym("call-void"),
                                "rt_acr_deliver_local_down",
                                sym("w"),
                                sym("imon"),
                                sym("raw_pid"),
                                sym("is_err")
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("mc"), sym("i64"), sym("mons")]],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("mc"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("wid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("mc")], 0]],
                                        vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("mc")], 8]]
                                    ],
                                    vec![sym("call-void"), "rt_w2p_mon_free", sym("mc")],
                                    vec![
                                        sym("call-void"),
                                        "rt_acr_deliver_local_down",
                                        sym("w"),
                                        sym("wid"),
                                        sym("raw_pid"),
                                        sym("is_err")
                                    ],
                                    vec![sym("set!"), sym("mc"), sym("nxt")]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_desc_release", sym("act")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_slot_oom",
            vec![vec![sym("w"), sym("i64")], vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tc"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("os"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 40]],
                            vec![sym("oe"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 48]]
                        ],
                        vec![sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                        vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                        vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                        vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                            vec![sym("sys-void"), sym("munmap"), sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 40, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 48, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 56, 0]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_reap_actor", sym("w"), sym("act"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_worker_entry",
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![sym("ts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                    vec![sym("oa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("pdl_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("probing"), sym("i64"), 0],
                    vec![sym("ran"), sym("i64"), 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, sym("tc")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0, 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]],
                    0,
                    sym("w")
                ],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 64, 1],
                vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("w"), 64], 129, 2147483647, 0, 0, 0],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("act"), sym("i64"), 0],
                            vec![sym("min_dl"), sym("i64"), 0],
                            vec![sym("pushed_timer"), sym("i64"), 0],
                            vec![sym("wake_peer_t"), sym("i64"), 0],
                            vec![sym("sim"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184]]
                        ],
                        vec![sym("call-void"), "rt_spin_lock", sym("w")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("tk"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144], 1]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144, sym("tk")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("th"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 24]],
                                    vec![sym("now"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("!="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 126472]], 0],
                                        0
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("all_p"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("=="), vec![sym("and"), sym("tk"), 15], 0],
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80], 0],
                                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8], 0]
                                                        ]
                                                    ],
                                                    1,
                                                    0
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("!="), sym("all_p"), 0],
                                                vec![
                                                    sym(">="),
                                                    vec![
                                                        sym("-"),
                                                        sym("tk"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 126480]], 0]
                                                    ],
                                                    2
                                                ]
                                            ],
                                            vec![
                                                sym("let-mv"),
                                                vec![vec![sym("rq"), sym("i64")], vec![sym("anow"), sym("i64")]],
                                                vec![sym("call"), "rt_acr_arm_pending_locked", sym("w"), sym("tc"), sym("tk"), sym("all_p")],
                                                vec![sym("if"), vec![sym("!="), sym("rq"), 0], vec![sym("set!"), sym("pushed_timer"), 1]],
                                                vec![sym("set!"), sym("now"), sym("anow")],
                                                vec![sym("set!"), sym("th"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 24]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("th"), 0],
                                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("th")], 0], 0],
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), vec![sym("and"), sym("tk"), 15], 0],
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80], 0],
                                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8], 0]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("fired"), sym("i64"), 0]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("now"), 0],
                                            vec![sym("set!"), sym("now"), vec![sym("call"), "rt_acr_clock_now", sym("tc")]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("th"), 0],
                                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("th")], 0], 0],
                                                vec![sym("<"), sym("fired"), 1024],
                                                vec![
                                                    sym("or"),
                                                    vec![sym("<"), sym("now"), 0],
                                                    vec![sym(">="), sym("now"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("th")], 16]]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("th")], 24]],
                                                    vec![sym("dl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("th")], 16]]
                                                ],
                                                vec![sym("call-void"), "rt_acr_theap_delete", sym("th"), 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 136, 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 144, 0],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], 4],
                                                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 128], sym("dl")]
                                                    ],
                                                    vec![
                                                        sym("let-mv"),
                                                        vec![vec![sym("_old_tm"), sym("i64")], vec![sym("tm_ok"), sym("b1")]],
                                                        vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16, 4, 0],
                                                        vec![
                                                            sym("if"),
                                                            sym("tm_ok"),
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 128, -1],
                                                                vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("cur")],
                                                                vec![sym("set!"), sym("pushed_timer"), 1]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("call-void"), "rt_acr_desc_release", sym("cur")],
                                                vec![sym("set!"), sym("fired"), vec![sym("+"), sym("fired"), 1]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("th"), 0],
                                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("th")], 0], 0]
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("min_dl"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("th")], 16]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("sim"), 0],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("!="),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_started"]],
                                            0
                                        ],
                                        0
                                    ],
                                    vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_pop_ready", sym("w")]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("streak"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 120]]],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 120, 0],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8], 0],
                                            vec![
                                                sym("or"),
                                                vec![sym("!="), sym("pushed_timer"), 0],
                                                vec![sym(">="), sym("streak"), 64],
                                                vec![sym("=="), vec![sym("and"), sym("tk"), 15], 0]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("rn"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80], 0],
                                                        vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0],
                                                        0
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("rn"), 0],
                                                vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("rn")]
                                            ],
                                            vec![sym("set!"), sym("act"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8]],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 56]]],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 56, 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8, sym("nxt")],
                                                vec![sym("call-void"), "rt_acr_runq_dec_locked", sym("w"), 1],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("nxt"), 0],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16, 0]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 1]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8], 0],
                                                vec![sym("set!"), sym("wake_peer_t"), 1]
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("set!"),
                                                sym("act"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80], 0],
                                                    vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0],
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("act"), 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 1],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("act"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("act"), 0],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 56]]],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 56, 0],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8, sym("nxt")],
                                                            vec![sym("call-void"), "rt_acr_runq_dec_locked", sym("w"), 1],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), sym("nxt"), 0],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16, 0]
                                                            ],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 1]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("pushed_timer"), 0],
                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8], 0]
                                ],
                                vec![sym("set!"), sym("wake_peer_t"), 1]
                            ],
                            vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("wake_peer_t"), 0],
                                vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("act"), 0],
                                    vec![sym("=="), sym("sim"), 0],
                                    vec![sym("=="), vec![sym("and"), sym("tk"), 7], 0],
                                    vec![
                                        sym("!="),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                                            0
                                        ],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0],
                                        vec![sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 0, 0, 0, 0]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("and"), sym("tk"), 63], 0],
                                        vec![sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 0, 0, 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pdl_i")], 0, 0],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("=="), sym("sim"), 0]],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("oa_i")], 0, 0],
                                        vec![sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 0, 0, 1, sym("oa_i")],
                                        vec![sym("set!"), sym("act"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oa_i")], 0]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("act"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("oa_i")], 0, 0],
                                        vec![sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 1, sym("oa_i"), sym("pdl_i")],
                                        vec![sym("set!"), sym("act"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oa_i")], 0]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("act"), 0],
                            vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_try_steal", sym("w")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("act"), 0],
                                vec![sym("!="), sym("ran"), 0],
                                vec![sym("=="), sym("sim"), 0],
                                vec![sym("=="), vec![sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0],
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pdl_i")], 0], 0]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("sp"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("sp"), 4096],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80], 0],
                                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8], 0]
                                        ],
                                        vec![sym("break")]
                                    ],
                                    vec![sym("spin-hint")],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("and"), sym("sp"), 255], 255],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_try_steal", sym("w")]],
                                            vec![sym("if"), vec![sym("!="), sym("act"), 0], vec![sym("break")]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("sp"), vec![sym("+"), sym("sp"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), sym("act"), 0],
                                        vec![
                                            sym("or"),
                                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80], 0],
                                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8], 0]
                                        ]
                                    ],
                                    vec![sym("continue")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("act"), 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("wseq_s"),
                                        sym("i64"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32]
                                    ],
                                    vec![
                                        sym("has_wsh"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("sim"), 0],
                                            vec![sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")],
                                            0
                                        ]
                                    ],
                                    vec![sym("smode"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("has_wsh"), 0], 2, 1]]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("tdp"),
                                            sym("ptr"),
                                            vec![
                                                sym("i64->ptr"),
                                                vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48], 124112]
                                            ]
                                        ],
                                        vec![sym("td"), sym("i64"), vec![sym("load"), sym("i64"), sym("tdp"), 0]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("td"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), sym("tdp"), 0, 0],
                                            vec![
                                                sym("xadd"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]],
                                                0,
                                                sym("td")
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("_sf_old"), sym("i64")], vec![sym("_sf_ok"), sym("b1")]],
                                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0, sym("smode")],
                                    vec![sym("call-void"), "rt_spin_lock", sym("w")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("local_head"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8]
                                            ],
                                            vec![
                                                sym("local_next"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("or"), vec![sym("!="), sym("local_head"), 0], vec![sym("!="), sym("local_next"), 0]],
                                                vec![
                                                    sym("or"),
                                                    vec![sym("=="), sym("sim"), 0],
                                                    vec![
                                                        sym("!="),
                                                        vec![
                                                            sym("load-acq"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_started"]],
                                                            0
                                                        ],
                                                        0
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0],
                                                vec![sym("continue")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), sym("smode"), 1],
                                            vec![sym("=="), sym("sim"), 0],
                                            vec![sym("!="), vec![sym("call"), "rt_acr_reactor_shard_has_waiters", sym("w")], 0]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0],
                                            vec![sym("continue")]
                                        ]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("lg_p"),
                                                sym("i64"),
                                                vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48], 124080]
                                            ],
                                            vec![sym("lg"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("lg_p")], 0]],
                                            vec![
                                                sym("mw"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![
                                                            sym("!="),
                                                            vec![
                                                                sym("load-acq"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_steal_enabled"]],
                                                                0
                                                            ],
                                                            0
                                                        ],
                                                        vec![
                                                            sym(">"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nworkers"]], 0],
                                                            1
                                                        ]
                                                    ],
                                                    1,
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("cand"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym("!="), sym("mw"), 0], vec![sym("=="), sym("lg"), 0]],
                                                    1,
                                                    0
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("cand"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("xadd"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                                    0,
                                                    1
                                                ],
                                                vec![sym("fence")]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("act"), vec![sym("call"), "rt_acr_try_steal", sym("w")]],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("=="), sym("act"), 0], vec![sym("=="), sym("sim"), 0]],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("oa_i")], 0, 0],
                                                vec![sym("call-void"), "rt_acr_reactor_steal_poll_peers", sym("w"), 1, sym("oa_i"), sym("pdl_i")],
                                                vec![sym("set!"), sym("act"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oa_i")], 0]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("act"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("cand"), 0],
                                                    vec![
                                                        sym("xadd"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                                        0,
                                                        -1
                                                    ]
                                                ],
                                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("seen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 168]],
                                                    vec![sym("pdl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pdl_i")], 0]],
                                                    vec![
                                                        sym("short"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("or"),
                                                                vec![sym("!="), vec![sym("and"), sym("seen"), 1], 0],
                                                                vec![sym("and"), vec![sym("!="), sym("mw"), 0], vec![sym("=="), sym("cand"), 0]]
                                                            ],
                                                            1,
                                                            0
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("watch"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("=="), sym("short"), 0],
                                                                vec![sym("!="), vec![sym("and"), sym("seen"), 2], 0],
                                                                vec![sym("!="), sym("cand"), 0],
                                                                vec![
                                                                    sym("=="),
                                                                    vec![
                                                                        sym("-"),
                                                                        vec![
                                                                            sym("load-acq"),
                                                                            sym("i64"),
                                                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_nappers"]],
                                                                            0
                                                                        ],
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
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym(">"), sym("pdl"), 0],
                                                        vec![sym("or"), vec![sym("=="), sym("min_dl"), 0], vec![sym("<"), sym("pdl"), sym("min_dl")]]
                                                    ],
                                                    vec![sym("set!"), sym("min_dl"), sym("pdl")]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("=="), sym("short"), 0],
                                                        vec![sym("=="), sym("watch"), 0],
                                                        vec![sym("!="), sym("cand"), 0]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("probing"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("set!"), sym("probing"), 0],
                                                                vec![
                                                                    sym("xadd"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_nappers"]],
                                                                    0,
                                                                    -1
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), vec![sym("call"), "rt_acr_peer_runnext_locked", sym("w")], 0],
                                                            vec![sym("set!"), sym("watch"), 1]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("or"), vec![sym("!="), sym("short"), 0], vec![sym("!="), sym("watch"), 0]],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("bd"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("+"),
                                                                    vec![sym("call"), "rt_acr_clock_now", sym("tc")],
                                                                    vec![sym("if"), vec![sym("!="), sym("short"), 0], 250000, 2000000]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("probing"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("set!"), sym("probing"), 1],
                                                                vec![
                                                                    sym("xadd"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_nappers"]],
                                                                    0,
                                                                    1
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("cand"), 0],
                                                            vec![
                                                                sym("xadd"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                                                0,
                                                                -1
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), sym("lg_p")],
                                                            0,
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), vec![sym("and"), sym("seen"), 1], 0],
                                                                4,
                                                                vec![sym("if"), vec![sym(">"), sym("lg"), 0], vec![sym("-"), sym("lg"), 1], 0]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("cand"), 0],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("or"), vec![sym("=="), sym("min_dl"), 0], vec![sym("<"), sym("bd"), sym("min_dl")]],
                                                            vec![sym("set!"), sym("min_dl"), sym("bd")]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("=="), sym("sim"), 0],
                                                        vec![sym("=="), vec![sym("and"), sym("seen"), 1], 0],
                                                        vec![sym("=="), sym("lg"), 0]
                                                    ],
                                                    vec![sym("call-void"), "rt_acr_slab_reclaim_idle", sym("w"), sym("wseq_s"), sym("min_dl")]
                                                ],
                                                vec![sym("set!"), sym("ran"), 0],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("smode"), 2],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("oa_i")], 0, 0],
                                                        vec![sym("call-void"), "rt_acr_reactor_poll_shard", sym("w"), 1, sym("min_dl"), 1, sym("oa_i")],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("cand"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![
                                                                    sym("xadd"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                                                    0,
                                                                    -1
                                                                ],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("lg_p")], 0, 4]
                                                            ]
                                                        ],
                                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0],
                                                        vec![sym("set!"), sym("act"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oa_i")], 0]],
                                                        vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("continue")]]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym(">"), sym("min_dl"), 0],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![sym("sec"), sym("i64"), vec![sym("udiv"), sym("min_dl"), 1000000000]],
                                                                    vec![sym("nsec"), sym("i64"), vec![sym("-"), sym("min_dl"), vec![sym("*"), sym("sec"), 1000000000]]],
                                                                    vec![sym("tsp"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]]
                                                                ],
                                                                vec![sym("store"), sym("i64"), sym("tsp"), 0, sym("sec")],
                                                                vec![sym("store"), sym("i64"), sym("tsp"), 8, sym("nsec")],
                                                                vec![
                                                                    sym("sys-void"),
                                                                    sym("futex"),
                                                                    vec![sym("+"), sym("w"), 32],
                                                                    137,
                                                                    sym("wseq_s"),
                                                                    sym("ts_i"),
                                                                    0,
                                                                    -1
                                                                ]
                                                            ],
                                                            vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("w"), 32], 128, sym("wseq_s"), 0, 0, 0]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("cand"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![
                                                                    sym("xadd"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                                                    0,
                                                                    -1
                                                                ],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("lg_p")], 0, 4]
                                                            ]
                                                        ],
                                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0],
                                                        vec![sym("continue")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("ran"), 1],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("probing"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("probing"), 0],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![
                                            sym("=="),
                                            vec![
                                                sym("xadd"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_nappers"]],
                                                0,
                                                -1
                                            ],
                                            1
                                        ],
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                                0
                                            ],
                                            0
                                        ],
                                        vec![sym("!="), vec![sym("call"), "rt_acr_peer_runnext_locked", sym("w")], 0]
                                    ],
                                    vec![sym("call-void"), "rt_acr_signal_sleeping_peer", sym("w")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32], 0],
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40], 0],
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24], 0],
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248], 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("call"), "rt_acr_stk_attach", sym("act")], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_acr_reap_actor", sym("w"), sym("act"), 1],
                                    vec![sym("continue")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32], 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("started"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24]
                                    ],
                                    vec![
                                        sym("ntc"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("started"), 0],
                                            vec![sym("call"), "rt_acr_tc_fresh"],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("=="),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_tc_oom"]], 0],
                                                    0
                                                ],
                                                vec![sym("call"), "rt_acr_tc_alloc"],
                                                0
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("ntc"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("set!"),
                                            sym("ntc"),
                                            vec![
                                                sym("load"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48]],
                                                124104
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_acr_clear_tc", sym("ntc")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ntc")], 0, sym("ntc")],
                                        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("ntc")], 65480, vec![None]],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192, 2]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("started"), 0],
                                    vec![
                                        sym("call-void"),
                                        "rt_acr_tc_snapshot",
                                        sym("ntc"),
                                        vec![
                                            sym("+"),
                                            vec![
                                                sym("+"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48]
                                            ],
                                            2560
                                        ],
                                        1
                                    ]
                                ],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32, sym("ntc")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24], 0],
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40], 0]
                            ],
                            vec![
                                sym("let-mv"),
                                vec![
                                    vec![sym("fstk"), sym("i64")],
                                    vec![sym("_ftc"), sym("i64")],
                                    vec![sym("_fns"), sym("i64")],
                                    vec![sym("_frb"), sym("i64")]
                                ],
                                vec![sym("call"), "rt_acr_alloc_actor_region"],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("fstk"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_acr_slot_oom", sym("w"), sym("act")],
                                        vec![sym("continue")]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40, sym("fstk")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24], 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("lns"),
                                        sym("i64"),
                                        vec![
                                            sym("+"),
                                            vec![
                                                sym("+"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48]
                                            ],
                                            3456
                                        ]
                                    ],
                                    vec![
                                        sym("srsp"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_acr_init_tc",
                                            sym("act"),
                                            sym("w"),
                                            sym("lns"),
                                            vec![
                                                sym("+"),
                                                sym("lns"),
                                                vec![
                                                    sym("load-acq"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                                                    0
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24, sym("srsp")]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("atc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]],
                                vec![
                                    sym("budget"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slice_budget"]],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("slice"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184], 0],
                                        sym("budget"),
                                        vec![sym("+"), 1, vec![sym("urem"), vec![sym("call"), "rt_acr_sim_rand"], sym("budget")]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122880]],
                                0,
                                sym("slice")
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122896]],
                                0,
                                sym("w")
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122912]], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122928]], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 88, sym("act")],
                            vec![
                                sym("call-void"),
                                "rt_acr_ctx_switch",
                                vec![sym("+"), sym("w"), 40],
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24],
                                sym("atc")
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("hprev"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 96]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("hprev"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 96, 0],
                                        vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("hprev"), 64]]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("act"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 88]],
                            vec![sym("set!"), sym("atc"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("yk"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122928]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("yk"), 1],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("wake_p"), sym("i64"), 0]],
                                        vec![sym("call-void"), "rt_spin_lock", sym("w")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 0],
                                        vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]
                                            ],
                                            vec![sym("set!"), sym("wake_p"), 1]
                                        ],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("wake_p"), 0],
                                            vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("=="), sym("yk"), 2], vec![sym("=="), sym("yk"), 6]],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("park_dl"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122936]], 0]
                                                ],
                                                vec![sym("stk_c"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40]],
                                                vec![sym("ssz_c"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48]],
                                                vec![
                                                    sym("detach"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("=="), sym("yk"), 6],
                                                            vec![
                                                                sym("!="),
                                                                vec![
                                                                    sym("load-acq"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                                                                    0
                                                                ],
                                                                0
                                                            ],
                                                            vec![sym("!="), sym("stk_c"), 0]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![
                                                                    sym(">"),
                                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]], 0],
                                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_cache"]], 0]
                                                                ],
                                                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168], 0],
                                                                vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                                                                vec![sym("!="), vec![sym("call"), "rt_acr_tc_clean", sym("atc")], 0]
                                                            ],
                                                            1,
                                                            0
                                                        ],
                                                        0
                                                    ]
                                                ],
                                                vec![
                                                    sym("b"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("+"),
                                                        vec![sym("+"), sym("stk_c"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48]],
                                                        2560
                                                    ]
                                                ],
                                                vec![
                                                    sym("blk_c"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248]
                                                ],
                                                vec![sym("sdet"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("detach"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("sc_act"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122944]], 0]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("sc_act"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122944]], 0, 0],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("atc"), 122952]], 0, 0],
                                                            vec![sym("call-void"), "rt_acr_desc_release", sym("sc_act")]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("!="), sym("detach"), 0], vec![sym("!="), sym("blk_c"), 0]],
                                                vec![
                                                    sym("set!"),
                                                    sym("sdet"),
                                                    vec![sym("call"), "rt_acr_stk_detach", sym("act"), sym("atc"), sym("blk_c")]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("!="), sym("detach"), 0], vec![sym("=="), sym("sdet"), 0]],
                                                vec![sym("call-void"), "rt_acr_tc_snapshot", sym("atc"), sym("b"), 0]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]],
                                                    vec![sym("wake_p"), sym("i64"), 0]
                                                ],
                                                vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("detach"), 0],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32, 0]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("sdet"), 0],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40, 0]
                                                ],
                                                vec![sym("call-void"), "rt_spin_lock", sym("w")],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168], 0],
                                                        vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 0],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                                                        vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("!="),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8],
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]
                                                            ],
                                                            vec![sym("set!"), sym("wake_p"), 1]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), sym("act")],
                                                            120,
                                                            vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 120], 1]
                                                        ],
                                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 4],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("=="),
                                                                vec![sym("call"), "rt_acr_park_timer_locked", sym("w"), sym("act"), sym("park_dl")],
                                                                0
                                                            ],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 0],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                                                                vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                                vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("detach"), 0],
                                                    vec![sym("call-void"), "rt_acr_tc_put", sym("atc")]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("sdet"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("cn"), sym("i64"), vec![sym("+"), sym("b"), 896]]],
                                                        vec![
                                                            sym("call-void"),
                                                            "rt_acr_free_actor_region",
                                                            sym("stk_c"),
                                                            0,
                                                            sym("cn"),
                                                            vec![
                                                                sym("+"),
                                                                sym("cn"),
                                                                vec![
                                                                    sym("load-acq"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                                                                    0
                                                                ]
                                                            ],
                                                            sym("ssz_c")
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("wake_p"), 0],
                                                    vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("=="), sym("yk"), 3], vec![sym("=="), sym("yk"), 4]],
                                            vec![
                                                sym("call-void"),
                                                "rt_acr_reap_actor",
                                                sym("w"),
                                                sym("act"),
                                                vec![sym("if"), vec![sym("=="), sym("yk"), 3], 0, 1]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("yk"), 5],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]],
                                                        vec![sym("wake_p"), sym("i64"), 0]
                                                    ],
                                                    vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                                                    vec![sym("call-void"), "rt_spin_lock", sym("w")],
                                                    vec![sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 216], 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 0],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                                                            vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                            vec![
                                                                sym("if"),
                                                                vec![
                                                                    sym("!="),
                                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8],
                                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]
                                                                ],
                                                                vec![sym("set!"), sym("wake_p"), 1]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 5],
                                                            vec![
                                                                sym("store"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), sym("act")],
                                                                120,
                                                                vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 120], 1]
                                                            ],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0]
                                                        ]
                                                    ],
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("wake_p"), 0],
                                                        vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                                                    ]
                                                ],
                                                vec![sym("sys-void"), sym("exit_group"), 125]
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
        vec![
            sym("routine"),
            "rt_acr_sim_release",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_seed"]], 0],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("sw"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("sw"), 0], vec![sym("ret")]],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_started"]],
                            0
                        ],
                        0
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_started"]],
                            0,
                            1
                        ],
                        vec![sym("fence")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("wk"), sym("i64"), vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("sw")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("wk"), 0],
                        vec![sym("call-void"), "rt_acr_signal_worker", sym("sw"), sym("wk")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_park_wait_io",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("while"),
                vec![sym("=="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 216, 0], 0],
                vec![
                    sym("if"),
                    vec![sym("<"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8], 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_sim_release"],
                        vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 216], 128, 0, 0, 0, 0]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                            vec![
                                sym("w"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]], 0]
                            ],
                            vec![
                                sym("sched_rsp"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 40]
                            ],
                            vec![
                                sym("sched_tc"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122928]], 0, 5],
                        vec![
                            sym("call-void"),
                            "rt_acr_ctx_switch",
                            vec![sym("+"), sym("act"), 24],
                            sym("sched_rsp"),
                            sym("sched_tc")
                        ],
                        vec![sym("call-void"), "rt_acr_finish_handoff"]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym(">="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8], 0],
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122880]],
                    0,
                    0
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_wake_from_io",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]]],
                vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 216, 1],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("widx"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("widx"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                            vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 216], 129, 1, 0, 0, 0],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("warr"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                                        0
                                    ]
                                ],
                                vec![sym("w"), sym("i64"), 0],
                                vec![sym("need_wake"), sym("i64"), 0],
                                vec![sym("wake_peer"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![sym("set!"), sym("w"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("widx"), 192]]],
                                vec![sym("call-void"), "rt_spin_lock", sym("w")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("widx2"),
                                            sym("i64"),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("widx2"), sym("widx")],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16], 5],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 0],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                                                    vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                    vec![sym("set!"), sym("wake_peer"), 1],
                                                    vec![sym("set!"), sym("need_wake"), vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("need_wake"), 0],
                                                            vec![
                                                                sym("=="),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8],
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("wake_peer"), 0]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                            vec![sym("break")]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                            vec![sym("set!"), sym("widx"), sym("widx2")],
                                            vec![sym("if"), vec![sym("<"), sym("widx"), 0], vec![sym("break")]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("need_wake"), 0],
                                vec![sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("wake_peer"), 0],
                                vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_probe_fsgsbase",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("!="), vec![sym("arch-id")], 0], vec![sym("ret"), 0]],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("afd"),
                        sym("i64"),
                        vec![
                            sym("sys"),
                            sym("openat"),
                            -100,
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_auxv_path"]],
                            524288,
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("afd"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("abuf"), sym("ptr"), vec![sym("alloca"), 1024]],
                        vec![sym("rem"), sym("i64"), 0],
                        vec![sym("use_fsgs"), sym("i64"), 0],
                        vec![sym("done_aux"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), sym("done_aux"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nr"),
                                    sym("i64"),
                                    vec![
                                        sym("sys"),
                                        sym("read"),
                                        sym("afd"),
                                        vec![sym("+"), vec![sym("ptr->i64"), sym("abuf")], sym("rem")],
                                        vec![sym("-"), 1024, sym("rem")]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("nr"), -4], vec![sym("continue")]],
                            vec![sym("if"), vec![sym("<="), sym("nr"), 0], vec![sym("break")]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("tot"), sym("i64"), vec![sym("+"), sym("rem"), sym("nr")]],
                                    vec![sym("off"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<="), vec![sym("+"), sym("off"), 16], sym("tot")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("at"), sym("i64"), vec![sym("load"), sym("i64"), sym("abuf"), sym("off")]],
                                            vec![
                                                sym("av"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), sym("abuf"), vec![sym("+"), sym("off"), 8]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("at"), 0],
                                            vec![sym("progn"), vec![sym("set!"), sym("done_aux"), 1], vec![sym("break")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("=="), sym("at"), 26], vec![sym("!="), vec![sym("and"), sym("av"), 2], 0]],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("use_fsgs"), 1],
                                                vec![sym("set!"), sym("done_aux"), 1],
                                                vec![sym("break")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 16]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("done_aux"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("new_rem"), sym("i64"), vec![sym("-"), sym("tot"), sym("off")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("off"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("j"), sym("i64"), 0]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<"), sym("j"), sym("new_rem")],
                                                    vec![
                                                        sym("store"),
                                                        sym("i8"),
                                                        sym("abuf"),
                                                        sym("j"),
                                                        vec![sym("load"), sym("i8"), sym("abuf"), vec![sym("+"), sym("off"), sym("j")]]
                                                    ],
                                                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("rem"), sym("new_rem")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("afd")],
                    vec![sym("ret"), sym("use_fsgs")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_probe_pagesz",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("ret"), 16384]],
                vec![
                    sym("portable"),
                    vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], vec![sym("ret"), 4096]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("afd"),
                                sym("i64"),
                                vec![
                                    sym("sys"),
                                    sym("openat"),
                                    -100,
                                    vec![sym("val->i64"), vec![sym("data"), "acr_d_auxv_path"]],
                                    524288,
                                    0
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("afd"), 0], vec![sym("ret"), 65536]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("abuf"), sym("ptr"), vec![sym("alloca"), 1024]],
                                vec![sym("tot"), sym("i64"), 0],
                                vec![sym("pg"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("tot"), 1024],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("nr"),
                                            sym("i64"),
                                            vec![
                                                sym("sys"),
                                                sym("read"),
                                                sym("afd"),
                                                vec![sym("+"), vec![sym("ptr->i64"), sym("abuf")], sym("tot")],
                                                vec![sym("-"), 1024, sym("tot")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("nr"), -4], vec![sym("continue")]],
                                    vec![sym("if"), vec![sym("<="), sym("nr"), 0], vec![sym("break")]],
                                    vec![sym("set!"), sym("tot"), vec![sym("+"), sym("tot"), sym("nr")]]
                                ]
                            ],
                            vec![sym("sys-void"), sym("close"), sym("afd")],
                            vec![
                                sym("let"),
                                vec![vec![sym("off"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![sym("<="), vec![sym("+"), sym("off"), 16], sym("tot")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("at"), sym("i64"), vec![sym("load"), sym("i64"), sym("abuf"), sym("off")]]],
                                        vec![sym("if"), vec![sym("=="), sym("at"), 0], vec![sym("break")]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("at"), 6],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("set!"),
                                                    sym("pg"),
                                                    vec![sym("load"), sym("i64"), sym("abuf"), vec![sym("+"), sym("off"), 8]]
                                                ],
                                                vec![sym("break")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 16]]
                                ]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("pg"), 0], vec![sym("ret"), 65536]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("pg"), 4096],
                                    vec![sym("=="), sym("pg"), 16384],
                                    vec![sym("=="), sym("pg"), 65536]
                                ],
                                vec![sym("ret"), sym("pg")]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_ensure_sched",
            None,
            sym("->"),
            None,
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_inited"]], 0],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![sym("call-void"), "rt_w2p_enter_multicore"],
            vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_ok"]],
            vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_err"]],
            vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_down"]],
            vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_normal"]],
            vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_error"]],
            vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_noproc"]],
            vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_exit"]],
            vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_kill"]],
            vec![sym("call"), "rt_acr_tbl_ensure"],
            vec![sym("call"), "rt_acr_ensure_main"],
            vec![
                sym("let"),
                vec![vec![sym("slk"), sym("i64"), vec![sym("sym-addr"), "acr_sched_lock"]]],
                vec![sym("call-void"), "rt_spin_lock", sym("slk")],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_inited"]], 0],
                        0
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("slk")], vec![sym("ret")]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tfd"), sym("i64"), vec![sym("sys"), sym("fcntl"), 0, 1030, 512]]],
                    vec![sym("if"), vec![sym(">="), sym("tfd"), 0], vec![sym("sys-void"), sym("close"), sym("tfd")]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ncpu"), sym("i64"), vec![sym("call"), "rt_w2p_count_online_cpus"]],
                        vec![
                            sym("def_w"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("ncpu"), 0],
                                1,
                                vec![sym("if"), vec![sym(">"), sym("ncpu"), 4], 4, sym("ncpu")]
                            ]
                        ],
                        vec![sym("sim_seed"), sym("i64"), vec![sym("call"), "rt_acr_parse_sim_seed"]],
                        vec![
                            sym("nw_env"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_workers"]],
                                18,
                                sym("def_w"),
                                1,
                                64
                            ]
                        ],
                        vec![sym("nw"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("sim_seed"), 0], 1, sym("nw_env")]],
                        vec![
                            sym("budget"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_budget"]],
                                17,
                                2000,
                                1,
                                100000000
                            ]
                        ],
                        vec![
                            sym("stk_kb"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_stack_kb"]],
                                19,
                                256,
                                64,
                                2048
                            ]
                        ],
                        vec![
                            sym("mframe"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_max_frame"]], 0]
                        ],
                        vec![
                            sym("guard_bytes"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("arch-id")], 1],
                                vec![sym("+"), 278528, vec![sym("and"), vec![sym("+"), sym("mframe"), 16383], -16384]],
                                vec![sym("+"), 266240, vec![sym("and"), vec![sym("+"), sym("mframe"), 4095], -4096]]
                            ]
                        ],
                        vec![
                            sym("stk_bytes"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("arch-id")], 1],
                                    vec![sym("and"), vec![sym("+"), vec![sym("*"), sym("stk_kb"), 1024], 16383], -16384],
                                    vec![sym("and"), vec![sym("+"), vec![sym("*"), sym("stk_kb"), 1024], 4095], -4096]
                                ],
                                sym("guard_bytes")
                            ]
                        ],
                        vec![
                            sym("max_live"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_max_live"]],
                                19,
                                100000,
                                1,
                                1000000
                            ]
                        ],
                        vec![
                            sym("max_mbox"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_max_mbox"]],
                                19,
                                1000000,
                                1,
                                100000000
                            ]
                        ],
                        vec![
                            sym("pool_cap"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_pool_cap"]],
                                19,
                                256,
                                0,
                                256
                            ]
                        ],
                        vec![
                            sym("steal_env"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_work_steal"]],
                                21,
                                1,
                                0,
                                1
                            ]
                        ],
                        vec![
                            sym("steal_en"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("!="), sym("sim_seed"), 0], 0, sym("steal_env")]
                        ],
                        vec![
                            sym("guard_pg"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_guard_pages"]],
                                22,
                                0,
                                0,
                                1
                            ]
                        ],
                        vec![
                            sym("slab_en"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("guard_pg"), 0],
                                0,
                                vec![
                                    sym("call"),
                                    "rt_acr_parse_env_u64",
                                    vec![sym("val->i64"), vec![sym("data"), "acr_d_env_slab"]],
                                    15,
                                    1,
                                    0,
                                    1
                                ]
                            ]
                        ],
                        vec![
                            sym("nur_kb"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_nursery_kb"]],
                                21,
                                16,
                                16,
                                256
                            ]
                        ],
                        vec![
                            sym("nur_bytes"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("arch-id")], 1],
                                vec![sym("and"), vec![sym("+"), vec![sym("*"), sym("nur_kb"), 1024], 16383], -16384],
                                vec![sym("and"), vec![sym("+"), vec![sym("*"), sym("nur_kb"), 1024], 4095], -4096]
                            ]
                        ],
                        vec![
                            sym("tc_cache"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_tc_cache"]],
                                19,
                                1024,
                                0,
                                1000000
                            ]
                        ],
                        vec![
                            sym("fsgs_env"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_fsgsbase"]],
                                19,
                                1,
                                0,
                                1
                            ]
                        ],
                        vec![
                            sym("use_fsgs"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("!="), sym("fsgs_env"), 0], vec![sym("call"), "rt_acr_probe_fsgsbase"], 0]
                        ],
                        vec![sym("tc_pgsz"), sym("i64"), vec![sym("call"), "rt_acr_probe_pagesz"]]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_use_fsgsbase"]],
                        0,
                        sym("use_fsgs")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_pgsz"]],
                        0,
                        sym("tc_pgsz")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_seed"]],
                        0,
                        sym("sim_seed")
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_rng"]],
                        0,
                        sym("sim_seed")
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_started"]],
                        0,
                        0
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("sim_seed"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("fail_reattach"),
                                    sym("i64"),
                                    vec![
                                        sym("call"),
                                        "rt_acr_parse_env_u64",
                                        vec![sym("val->i64"), vec![sym("data"), "acr_d_env_sim_tc_oom"]],
                                        21,
                                        0,
                                        0,
                                        1
                                    ]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_tc_oom"]],
                                0,
                                sym("fail_reattach")
                            ]
                        ]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                        0,
                        sym("slab_en")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                        0,
                        sym("nur_bytes")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_cache"]],
                        0,
                        sym("tc_cache")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_pool_cap"]],
                        0,
                        sym("pool_cap")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_steal_enabled"]],
                        0,
                        sym("steal_en")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nworkers"]],
                        0,
                        sym("nw")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slice_budget"]],
                        0,
                        sym("budget")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_stack_bytes"]],
                        0,
                        sym("stk_bytes")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_guard_bytes"]],
                        0,
                        sym("guard_bytes")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_max_live"]],
                        0,
                        sym("max_live")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_max_mbox"]],
                        0,
                        sym("max_mbox")
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("wbytes"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("+"), vec![sym("*"), sym("nw"), 192], 4095], -4096]
                            ],
                            vec![sym("warr"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("wbytes"), 3, 34, -1, 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("warr"), 0], vec![sym("u>"), sym("warr"), -4096]],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                            0,
                            sym("warr")
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("i"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("nw")],
                                vec![
                                    sym("impl"),
                                    vec![
                                        sym("apple"),
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("w"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("i"), 192]]],
                                                vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("tc"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                                    vec![sym("ret")]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("slab_en"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("etc"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("<="), sym("etc"), 0], vec![sym("u>"), sym("etc"), -4096]],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                                            vec![sym("ret")]
                                                        ]
                                                    ],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 124104, sym("etc")]
                                                ]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72, sym("i")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184, sym("sim_seed")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, sym("tc")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122880]],
                                                0,
                                                1125899906842624
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0, 0],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]],
                                                0,
                                                sym("w")
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("<"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_pal_thread_spawn_tc",
                                                        vec![sym("sym-addr"), "rt_acr_worker_entry"],
                                                        sym("w"),
                                                        sym("tc"),
                                                        sym("tid_out")
                                                    ],
                                                    0
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("slab_en"), 0],
                                                        vec![
                                                            sym("sys-void"),
                                                            sym("munmap"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 124104],
                                                            131072
                                                        ]
                                                    ],
                                                    vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                                    vec![sym("ret")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("android"),
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("w"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("i"), 192]]],
                                                vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("tc"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                                    vec![sym("ret")]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("slab_en"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("etc"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("<="), sym("etc"), 0], vec![sym("u>"), sym("etc"), -4096]],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                                            vec![sym("ret")]
                                                        ]
                                                    ],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 124104, sym("etc")]
                                                ]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72, sym("i")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184, sym("sim_seed")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, sym("tc")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122880]],
                                                0,
                                                1125899906842624
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0, 0],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]],
                                                0,
                                                sym("w")
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("<"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_pal_thread_spawn_tc",
                                                        vec![sym("sym-addr"), "rt_acr_worker_entry"],
                                                        sym("w"),
                                                        sym("tc"),
                                                        sym("tid_out")
                                                    ],
                                                    0
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("slab_en"), 0],
                                                        vec![
                                                            sym("sys-void"),
                                                            sym("munmap"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 124104],
                                                            131072
                                                        ]
                                                    ],
                                                    vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                                    vec![sym("ret")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("portable"),
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("w"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("i"), 192]]],
                                                vec![
                                                    sym("map_sz"),
                                                    sym("i64"),
                                                    vec![sym("if"), vec![sym("=="), sym("slab_en"), 0], 2097152, 2228224]
                                                ],
                                                vec![sym("stk"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("map_sz"), 3, 34, -1, 0]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("<="), sym("stk"), 0], vec![sym("u>"), sym("stk"), -4096]],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                                    vec![sym("ret")]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("<"), vec![sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                                    vec![sym("ret")]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("tc"),
                                                        sym("i64"),
                                                        vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, vec![sym("+"), sym("stk"), 131072], 0, 0, 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("tc"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                                                        vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                                        vec![sym("ret")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("slab_en"), 0],
                                                    vec![
                                                        sym("store"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), sym("tc")],
                                                        124104,
                                                        vec![sym("+"), sym("stk"), 2097152]
                                                    ]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72, sym("i")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184, sym("sim_seed")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, sym("tc")],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122880]],
                                                    0,
                                                    1125899906842624
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0, 0],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]],
                                                    0,
                                                    sym("w")
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("tid"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("call"),
                                                                "rt_clone_thread",
                                                                vec![sym("sym-addr"), "rt_acr_worker_entry"],
                                                                sym("w"),
                                                                vec![sym("+"), sym("stk"), 2097136],
                                                                sym("tc")
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("tid"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            vec![sym("sys-void"), sym("munmap"), sym("stk"), sym("map_sz")],
                                                            vec![sym("call-void"), "rt_spin_unlock", sym("slk")],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_sched_err"]],
                                                            vec![sym("ret")]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("j"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("j"), sym("nw")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("w"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("j"), 192]]]],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 64], 0],
                                        vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("w"), 64], 128, 0, 0, 0, 0]
                                    ]
                                ],
                                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                            ]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_inited"]], 0, 1],
                        vec![sym("call-void"), "rt_spin_unlock", sym("slk")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reclaim_heap_keep_rb",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_w2p_pool_reset_scratch"],
            vec![sym("tc-store"), sym("is-major"), 0],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69632]], 0],
                    0
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                        vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]],
                        vec![sym("alt_s"), sym("i64"), vec![sym("tc-load"), sym("old-alt-start")]],
                        vec![sym("alt_e"), sym("i64"), vec![sym("tc-load"), sym("old-alt-end")]],
                        vec![sym("rb"), sym("i64"), vec![sym("tc-load"), sym("remset-buf")]],
                        vec![sym("rc"), sym("i64"), vec![sym("tc-load"), sym("remset-cap")]],
                        vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                        vec![sym("sys-void"), sym("munmap"), sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                    ],
                    vec![sym("tc-store"), sym("old-start"), 0],
                    vec![sym("tc-store"), sym("old-end"), 0],
                    vec![sym("tc-store"), sym("old-bump"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("alt_s"), 0],
                            vec![sym("!="), sym("alt_s"), sym("os")],
                            vec![sym("!="), sym("alt_s"), sym("ns")],
                            vec![sym("u>"), sym("alt_e"), sym("alt_s")]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]]
                    ],
                    vec![sym("tc-store"), sym("old-alt-start"), 0],
                    vec![sym("tc-store"), sym("old-alt-end"), 0],
                    vec![sym("tc-store"), sym("remset-count"), 0],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("rb"), 0], vec![sym("!="), sym("rc"), 512]],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("rc"), 0],
                                vec![sym("sys-void"), sym("munmap"), sym("rb"), vec![sym("shl"), sym("rc"), 3]]
                            ],
                            vec![sym("tc-store"), sym("remset-buf"), 0],
                            vec![sym("tc-store"), sym("remset-cap"), 0]
                        ]
                    ],
                    vec![
                        sym("tc-store"),
                        sym("semi-size"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                            0
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_actor_catch",
            vec![vec![sym("msg"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("sv"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122920]], 0]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122904]],
                    0,
                    vec![
                        sym("+"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122904]], 0],
                        1
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63392]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 504]], 0, 0],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69632]], 0],
                        0
                    ],
                    vec![sym("progn"), vec![sym("sys-void"), sym("exit_group"), 125], vec![sym("ret")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sv"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_err_pfx"]],
                        vec![sym("call-void"), "rt_write_cstr", 2, sym("msg")],
                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_nl"]],
                        vec![sym("sys-void"), sym("exit_group"), 1],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 344]],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 352]],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 8]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 360]],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 16]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 376]],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 24]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 384]],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 32]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 392]],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 40]
                ],
                vec![sym("call-void"), "rt_sb_unlock_locks", sym("msg")],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("node"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 400]], 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("node"), 0], vec![sym("break")]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 400]],
                            0,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("node"), 33554424]], 0]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("node"), 33554432]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 280]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 288]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 296]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 304]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 480]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 488]], 0, 0],
                vec![
                    sym("let"),
                    vec![vec![sym("sblim"), sym("i64"), vec![sym("tc-load"), sym("sb-stack-limit")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("sblim"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("tc-store"), sym("sb-stack-limit"), 0],
                            vec![sym("sys-void"), sym("munmap"), vec![sym("-"), sym("sblim"), 131072], 16777216]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_reclaim_heap_keep_rb", sym("tc")],
                vec![sym("hp-set"), vec![sym("tc-load"), sym("nursery-start")]],
                vec![sym("hl-set"), vec![sym("tc-load"), sym("nursery-end")]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122904]], 0, 0],
                vec![sym("call-void"), "rt_acr_actor_finish", 1],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_apply_list_entry",
            None,
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 122888]], 0]
                    ],
                    vec![sym("sv"), sym("ptr"), vec![sym("alloca"), 48]],
                    vec![sym("sw0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 224]],
                    vec![sym("sw1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 232]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 232, 0],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 224, 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 344]], 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    8,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 352]], 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    16,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 360]], 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    24,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 376]], 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    32,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 384]], 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    40,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 392]], 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 122920]],
                    0,
                    vec![sym("ptr->i64"), sym("sv")]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                    vec![
                        sym("let"),
                        vec![vec![sym("kmsg"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 112]]],
                        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("act")], 104, vec![None]],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 112, 0],
                        vec![sym("call-void"), "rt_acr_sarg_free", sym("kmsg")],
                        vec![sym("call-void"), "rt_acr_actor_finish", 1]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 63392]],
                    0,
                    vec![sym("sym-addr"), "rt_acr_actor_catch"]
                ],
                vec![sym("tc-store"), sym("sandbox"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("fn"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("act")], 104]],
                        vec![sym("amsg"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 112]]
                    ],
                    vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("act")], 104, vec![None]],
                    vec![
                        sym("let"),
                        vec![vec![sym("args"), sym("val"), vec![None]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("amsg"), 0],
                            vec![
                                sym("if"),
                                vec![sym("u<="), sym("amsg"), 15],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("w0"), sym("i64"), sym("sw0")],
                                        vec![sym("w1"), sym("i64"), sym("sw1")],
                                        vec![sym("argc"), sym("i64"), vec![sym("and"), sym("amsg"), 3]],
                                        vec![sym("v0"), sym("val"), vec![None]]
                                    ],
                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 112, 0],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("amsg"), 4], 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("p0"), sym("i64"), vec![sym("call"), "rt_alloc", 16]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("p0"), 0],
                                                vec![sym("call-void"), "rt_gc_oom"],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p0")], 0, 4168],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p0")], 8, sym("w0")],
                                                    vec![sym("set!"), sym("v0"), vec![sym("i64->val"), vec![sym("or"), sym("p0"), 5]]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("set!"),
                                            sym("v0"),
                                            vec![sym("if"), vec![sym("=="), sym("w0"), 6], vec![sym("true")], vec![sym("i64->val"), sym("w0")]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("argc"), 1],
                                        vec![sym("set!"), sym("args"), vec![sym("call"), "rt_b_cons", sym("v0"), vec![None]]],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("v1"), sym("val"), vec![None]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("and"), sym("amsg"), 8], 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("p1"), sym("i64"), vec![sym("call"), "rt_alloc", 16]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("p1"), 0],
                                                        vec![sym("call-void"), "rt_gc_oom"],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p1")], 0, 4168],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p1")], 8, sym("w1")],
                                                            vec![sym("set!"), sym("v1"), vec![sym("i64->val"), vec![sym("or"), sym("p1"), 5]]]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("set!"),
                                                    sym("v1"),
                                                    vec![sym("if"), vec![sym("=="), sym("w1"), 6], vec![sym("true")], vec![sym("i64->val"), sym("w1")]]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("tail1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("v1"), vec![None]]]],
                                                vec![sym("set!"), sym("args"), vec![sym("call"), "rt_b_cons", sym("v0"), sym("tail1")]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("dec"), sym("val")], vec![sym("ok"), sym("i64")]],
                                    vec![sym("call"), "rt_wire_decode", sym("amsg")],
                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 112, 0],
                                    vec![sym("call-void"), "rt_acr_sarg_free", sym("amsg")],
                                    vec![sym("if"), vec![sym("!="), sym("ok"), 0], vec![sym("set!"), sym("args"), sym("dec")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("_ign"), sym("val"), vec![sym("call-rt"), "rt_apply_list", sym("fn"), sym("args")]]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_actor_entry",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_acr_finish_handoff"],
            vec![
                sym("let"),
                vec![vec![sym("_res"), sym("val"), vec![sym("call"), "rt_acr_apply_list_entry"]]],
                vec![sym("call-void"), "rt_acr_actor_finish", 0],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_actor_finish",
            vec![vec![sym("err_in"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc1"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 122888]], 0]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("is_err"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("err_in"), 0],
                                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2]
                                ],
                                0,
                                1
                            ]
                        ],
                        vec![
                            sym("pbatch"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 232]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("pbatch"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 224, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 232, 0],
                            vec![sym("call-void"), "rt_w2p_msg_free", sym("pbatch")]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 63392]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 122920]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 122904]], 0, 1],
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("node"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 400]], 0]
                                ]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("node"), 0], vec![sym("break")]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 400]],
                                0,
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("node"), 33554424]], 0]
                            ],
                            vec![sym("sys-void"), sym("munmap"), sym("node"), 33554432]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sblim"), sym("i64"), vec![sym("tc-load"), sym("sb-stack-limit")]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sblim"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("tc-store"), sym("sb-stack-limit"), 0],
                                vec![sym("sys-void"), sym("munmap"), vec![sym("-"), sym("sblim"), 131072], 16777216]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69648]], 0],
                            0
                        ],
                        vec![sym("call-void"), "rt_w2p_sbin_release_all", 1],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69704]], 0],
                                    0
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69704]], 0, 0]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69712]], 0],
                                    0
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69712]], 0, 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69720]], 0],
                            0
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc1"), 0],
                            vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc1")],
                            vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc1")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                            vec![sym("nsz"), sym("i64"), vec![sym("tc-load"), sym("nursery-size")]],
                            vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                            vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]],
                            vec![sym("alt_s"), sym("i64"), vec![sym("tc-load"), sym("old-alt-start")]],
                            vec![sym("alt_e"), sym("i64"), vec![sym("tc-load"), sym("old-alt-end")]],
                            vec![sym("rb"), sym("i64"), vec![sym("tc-load"), sym("remset-buf")]],
                            vec![sym("rc"), sym("i64"), vec![sym("tc-load"), sym("remset-cap")]]
                        ],
                        vec![sym("hp-set"), 0],
                        vec![sym("hl-set"), 0],
                        vec![sym("tc-store"), sym("nursery-start"), 0],
                        vec![sym("tc-store"), sym("nursery-end"), 0],
                        vec![sym("tc-store"), sym("nursery-size"), 0],
                        vec![sym("tc-store"), sym("old-start"), 0],
                        vec![sym("tc-store"), sym("old-end"), 0],
                        vec![sym("tc-store"), sym("old-bump"), 0],
                        vec![sym("tc-store"), sym("old-alt-start"), 0],
                        vec![sym("tc-store"), sym("old-alt-end"), 0],
                        vec![sym("tc-store"), sym("remset-buf"), 0],
                        vec![sym("tc-store"), sym("remset-count"), 0],
                        vec![sym("tc-store"), sym("remset-cap"), 0],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("base_nsz"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                                        0
                                    ]
                                ],
                                vec![sym("stk1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40]],
                                vec![sym("ssz1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48]],
                                vec![
                                    sym("slab1"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("stk1"), 0],
                                            vec![
                                                sym("!="),
                                                vec![
                                                    sym("load-acq"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                                                    0
                                                ],
                                                0
                                            ]
                                        ],
                                        1,
                                        0
                                    ]
                                ],
                                vec![
                                    sym("cns"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("slab1"), 0],
                                        vec![sym("+"), vec![sym("+"), sym("stk1"), sym("ssz1")], 3456],
                                        vec![sym("+"), sym("tc1"), 123008]
                                    ]
                                ],
                                vec![sym("keep_ns"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("ns"), sym("cns")], 1, 0]],
                                vec![
                                    sym("keep_rb"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("=="), sym("rb"), vec![sym("+"), sym("cns"), sym("base_nsz")]], 1, 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("keep_ns"), 0],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 122968]],
                                    0,
                                    sym("ns")
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 122968]], 0, 0],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym(">"), sym("nsz"), 0]],
                                        vec![sym("sys-void"), sym("munmap"), sym("ns"), sym("nsz")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("keep_rb"), 0],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 122976]],
                                    0,
                                    sym("rb")
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 122976]], 0, 0],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("rb"), 0], vec![sym(">"), sym("rc"), 0]],
                                        vec![sym("sys-void"), sym("munmap"), sym("rb"), vec![sym("shl"), sym("rc"), 3]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                            vec![sym("sys-void"), sym("munmap"), sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("alt_s"), 0],
                                vec![sym("!="), sym("alt_s"), sym("os")],
                                vec![sym("!="), sym("alt_s"), sym("ns")],
                                vec![sym("u>"), sym("alt_e"), sym("alt_s")]
                            ],
                            vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("is_err"), 0],
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2]
                        ],
                        vec![sym("set!"), sym("is_err"), 1]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 122928]],
                        0,
                        vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 3, 4]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("w1"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 122896]], 0]
                            ],
                            vec![
                                sym("sched_rsp"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w1")], 40]
                            ],
                            vec![
                                sym("sched_tc"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w1")], 48]
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_acr_ctx_switch",
                            vec![sym("+"), sym("act"), 24],
                            sym("sched_rsp"),
                            sym("sched_tc")
                        ]
                    ],
                    vec![sym("sys-void"), sym("exit_group"), 124],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_poll_slow",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("act"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122880]],
                            0,
                            1125899906842624
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym(">"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122904]], 0],
                        0
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122912]], 0, 1],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_killed"]],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("w"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]], 0]
                        ],
                        vec![
                            sym("sched_rsp"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 40]
                        ],
                        vec![
                            sym("sched_tc"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122912]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122928]], 0, 1],
                    vec![
                        sym("call-void"),
                        "rt_acr_ctx_switch",
                        vec![sym("+"), sym("act"), 24],
                        sym("sched_rsp"),
                        sym("sched_tc")
                    ],
                    vec![sym("call-void"), "rt_acr_finish_handoff"],
                    vec![sym("ret")]
                ]
            ]
        ]
    ]
}

/// Return Alien-S v2 routines implementing the 7 ACR actor ABI entries and mailbox recv engine.
// local
fn xa_acr_rt_abi_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_park_evac",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("act"), 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248], 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                            0
                        ],
                        0
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("<="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]], 0],
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_cache"]], 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("stk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40]],
                        vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 48]],
                        vec![sym("top"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("stk"), sym("ssz")], 2560]],
                        vec![sym("cns"), sym("i64"), vec![sym("+"), sym("top"), 896]],
                        vec![
                            sym("nsz"),
                            sym("i64"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("stk"), 0],
                            vec![sym("=="), sym("tc"), vec![sym("+"), sym("stk"), sym("ssz")]]
                        ],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168], 0],
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2]
                        ],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("call"), "rt_acr_tc_clean", sym("tc")], 0],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 16], sym("cns")],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 24],
                                vec![sym("+"), sym("cns"), sym("nsz")]
                            ],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 120],
                                vec![sym("+"), sym("cns"), sym("nsz")]
                            ],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 136], 512],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 64], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 96], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 280], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 480], 0],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]], 0],
                                0
                            ],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0],
                                0
                            ]
                        ],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 344], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 352], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 360], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 376], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 384], 0],
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 392], 0]
                        ],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sv"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122920]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u<"), sym("sv"), sym("stk")],
                                vec![sym("u>"), vec![sym("+"), sym("sv"), 48], sym("top")]
                            ],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 0], 0],
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 8], 0],
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 16], 0],
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 24], 0],
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 32], 0],
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 40], 0]
                            ],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("used"), sym("i64"), vec![sym("-"), vec![sym("hp-get")], sym("cns")]],
                            vec![sym("fpv"), sym("i64"), vec![sym("fp-get")]],
                            vec![sym("os"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 40]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("used"), 0],
                                vec![sym(">"), sym("used"), sym("nsz")],
                                vec![sym("u<="), sym("fpv"), sym("stk")],
                                vec![sym("u>="), sym("fpv"), sym("top")]
                            ],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("os"), 0],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym(">"), sym("used"), 1024],
                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 104], 0],
                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 112], 0],
                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 128], 0]
                                ],
                                vec![sym("ret")]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("u>"),
                                    vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 56], sym("used")],
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 48]
                                ],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("himg"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("os"), 0], sym("used"), 0]],
                                vec![
                                    sym("need"),
                                    sym("i64"),
                                    vec![
                                        sym("+"),
                                        vec![
                                            sym("+"),
                                            vec![sym("+"), 64, sym("himg")],
                                            vec![sym("+"), 32, vec![sym("shl"), vec![sym("call"), "rt_acr_snap_nnz", sym("tc")], 3]]
                                        ],
                                        vec![sym("+"), vec![sym("-"), sym("top"), sym("fpv")], 256]
                                    ]
                                ],
                                vec![sym("cls"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("need"), 1], 6]]
                            ],
                            vec![sym("if"), vec![sym(">"), sym("cls"), 31], vec![sym("ret")]],
                            vec![
                                sym("let"),
                                vec![vec![sym("blk"), sym("i64"), vec![sym("call"), "rt_acr_cblk_alloc", sym("cls")]]],
                                vec![sym("if"), vec![sym("=="), sym("blk"), 0], vec![sym("ret")]],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0, sym("cls")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 24, 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("hlen"), sym("i64"), 0],
                                        vec![
                                            sym("remcnt"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 128]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym(">"), sym("used"), 0], vec![sym("!="), sym("remcnt"), 0]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("os"), 0],
                                            vec![sym("call-void"), "rt_gc_entry"],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("g0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 144]],
                                                    vec![sym("g1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 152]],
                                                    vec![sym("g2"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 160]],
                                                    vec![sym("g3"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 168]]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 40, vec![sym("+"), sym("blk"), 64]],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 56, vec![sym("+"), sym("blk"), 64]],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("tc")],
                                                    48,
                                                    vec![sym("+"), vec![sym("+"), sym("blk"), 64], sym("used")]
                                                ],
                                                vec![sym("call-void"), "rt_gc_entry"],
                                                vec![
                                                    sym("set!"),
                                                    sym("hlen"),
                                                    vec![
                                                        sym("-"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 56],
                                                        vec![sym("+"), sym("blk"), 64]
                                                    ]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 40, 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 48, 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 56, 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 144, sym("g0")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 152, sym("g1")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 160, sym("g2")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 168, sym("g3")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 16, sym("hlen")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("!="), vec![sym("hp-get")], sym("cns")],
                                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 128], 0]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 24, 2]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248, sym("blk")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_park_restore",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![vec![sym("blk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248]]],
                    vec![sym("if"), vec![sym("=="), sym("blk"), 0], vec![sym("ret")]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("hlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 16]],
                            vec![sym("fl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 24]],
                            vec![sym("ns"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 16]],
                            vec![sym("ne"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 24]],
                            vec![sym("nb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("hlen"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("g0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 144]],
                                    vec![sym("g1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 152]],
                                    vec![sym("g2"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 160]],
                                    vec![sym("g3"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 168]],
                                    vec![sym("nsz0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 32]],
                                    vec![sym("hb"), sym("i64"), vec![sym("+"), sym("blk"), 64]]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 40, sym("ns")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 56, sym("ns")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 48, sym("ne")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 16, sym("hb")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("tc")],
                                    24,
                                    vec![sym("+"), sym("hb"), sym("hlen")]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 32, sym("hlen")],
                                vec![sym("hp-set"), vec![sym("+"), sym("hb"), sym("hlen")]],
                                vec![sym("hl-set"), vec![sym("+"), sym("hb"), sym("hlen")]],
                                vec![sym("call-void"), "rt_gc_entry"],
                                vec![sym("set!"), sym("nb"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 56]],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 16, sym("ns")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 24, sym("ne")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 32, sym("nsz0")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 40, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 48, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 56, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 144, sym("g0")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 152, sym("g1")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 160, sym("g2")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 168, sym("g3")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym(">"), sym("hlen"), 0], vec![sym("=="), vec![sym("and"), sym("fl"), 2], 0]],
                            vec![sym("progn"), vec![sym("hp-set"), sym("nb")], vec![sym("hl-set"), sym("ne")]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248, 0],
                        vec![sym("call-void"), "rt_acr_cblk_free", sym("blk")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_clock_now",
            vec![vec![sym("stc"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                vec![
                    sym("if"),
                    vec![
                        sym(">"),
                        sym("now"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("stc"), 126464]], 0]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("stc"), 126464]],
                        0,
                        sym("now")
                    ]
                ],
                vec![sym("ret"), sym("now")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dl_after",
            vec![vec![sym("now"), sym("i64")], vec![sym("rel_ns"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<"), sym("now"), 0], vec![sym("ret"), 1]],
            vec![
                sym("if"),
                vec![sym(">"), sym("rel_ns"), vec![sym("-"), 9223372036854775807, sym("now")]],
                vec![sym("ret"), 9223372036854775807]
            ],
            vec![sym("ret"), vec![sym("+"), sym("now"), sym("rel_ns")]]
        ],
        vec![
            sym("routine"),
            "rt_acr_park_timer_locked",
            vec![vec![sym("w"), sym("i64")], vec![sym("act"), sym("i64")], vec![sym("park_dl"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym(">"), sym("park_dl"), 0],
                vec![
                    sym("progn"),
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, sym("park_dl")],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 144], 0],
                        vec![
                            sym("ret"),
                            vec![sym("call"), "rt_acr_timer_insert_locked", sym("w"), sym("act"), sym("park_dl")]
                        ]
                    ],
                    vec![sym("call-void"), "rt_acr_timer_update_locked", sym("w"), sym("act"), sym("park_dl")],
                    vec![sym("ret"), 1]
                ]
            ],
            vec![sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("act")],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
            vec![sym("if"), vec![sym(">"), sym("park_dl"), -2], vec![sym("ret"), 1]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("stc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48]],
                    vec![
                        sym("n"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("stc"), 126472]], 0]
                    ],
                    vec![sym("rel"), sym("i64"), vec![sym("-"), -2, sym("park_dl")]],
                    vec![sym("tk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("n"), 32],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("dl"),
                                sym("i64"),
                                vec![sym("call"), "rt_acr_dl_after", vec![sym("call"), "rt_acr_clock_now", sym("stc")], sym("rel")]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, sym("dl")],
                        vec![sym("ret"), vec![sym("call"), "rt_acr_timer_insert_locked", sym("w"), sym("act"), sym("dl")]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("e"),
                            sym("i64"),
                            vec![sym("+"), vec![sym("+"), sym("stc"), 126488], vec![sym("shl"), sym("n"), 5]]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, -2],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("n"), 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("stc"), 126480]],
                            0,
                            sym("tk")
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0, sym("act")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("e")],
                        8,
                        vec![sym("call"), "rt_acr_park_key", sym("act")]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 16, sym("rel")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24, sym("tk")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("stc"), 126472]],
                        0,
                        vec![sym("+"), sym("n"), 1]
                    ],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_park_key",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("or"),
                    vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0], 32],
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 120], 4294967295]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_arm_pending_locked",
            vec![
                vec![sym("w"), sym("i64")],
                vec![sym("stc"), sym("i64")],
                vec![sym("tk"), sym("i64")],
                vec![sym("all_p"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("n"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("stc"), 126472]], 0]
                    ],
                    vec![sym("i"), sym("i64"), 0],
                    vec![sym("kept"), sym("i64"), 0],
                    vec![sym("now"), sym("i64"), 0],
                    vec![sym("requeued"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("e"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("+"), sym("stc"), 126488], vec![sym("shl"), sym("i"), 5]]
                            ],
                            vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16], 4],
                                vec![
                                    sym("=="),
                                    vec![sym("call"), "rt_acr_park_key", sym("act")],
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 8]
                                ],
                                vec![
                                    sym("=="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 8],
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72]
                                ],
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128], -2],
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 144], 0]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("!="), sym("all_p"), 0],
                                    vec![
                                        sym(">="),
                                        vec![
                                            sym("-"),
                                            sym("tk"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("e"), 24]], 0]
                                        ],
                                        2
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("now"), 0],
                                        vec![sym("set!"), sym("now"), vec![sym("call"), "rt_acr_clock_now", sym("stc")]]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("dl"),
                                                sym("i64"),
                                                vec![
                                                    sym("call"),
                                                    "rt_acr_dl_after",
                                                    sym("now"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 16]
                                                ]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, sym("dl")],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("call"), "rt_acr_timer_insert_locked", sym("w"), sym("act"), sym("dl")], 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                                                vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                vec![sym("set!"), sym("requeued"), 1]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("ke"),
                                            sym("i64"),
                                            vec![sym("+"), vec![sym("+"), sym("stc"), 126488], vec![sym("shl"), sym("kept"), 5]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("ke"), sym("e")],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ke")], 0, sym("act")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("ke")],
                                                8,
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 8]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("ke")],
                                                16,
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 16]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("ke")],
                                                24,
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("kept"), vec![sym("+"), sym("kept"), 1]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("stc"), 126472]],
                    0,
                    sym("kept")
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("kept"), 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("stc"), 126480]],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("stc"), 126512]], 0]
                    ]
                ],
                vec![sym("ret"), sym("requeued"), sym("now")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_recv_mbox_impl",
            vec![vec![sym("dl_ns"), sym("i64")]],
            sym("->"),
            vec![sym("val"), sym("i64")],
            vec![
                sym("let"),
                vec![vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("act0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 122888]], 0]
                        ],
                        vec![sym("is_green"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("act0"), 0], 1, 0]],
                        vec![
                            sym("act"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("act0"), 0],
                                sym("act0"),
                                vec![sym("call"), "rt_acr_current_actor"]
                            ]
                        ],
                        vec![sym("ts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("is_green"), 0],
                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_killed"]],
                                vec![sym("ret"), vec![None], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("is_green"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("hw"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 122960]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("hw"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("word"), sym("i64"), vec![sym("xor"), sym("hw"), 3]]],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 122960]], 0, 0],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("word"), 7], 0],
                                            vec![sym("ret"), vec![sym("i64->val"), sym("word")], 1]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("word"), 7], 2],
                                            vec![sym("ret"), vec![sym("call"), "rt_acr_decode_local_down", sym("word")], 1]
                                        ],
                                        vec![
                                            sym("ret"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("word"), 6],
                                                vec![sym("true")],
                                                vec![sym("i64->val"), sym("word")]
                                            ],
                                            1
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("sp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 232]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("sp"), 0],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ri"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 24]],
                                        vec![
                                            sym("word"),
                                            sym("i64"),
                                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], sym("ri"), 8, 40]
                                        ],
                                        vec![sym("next_i"), sym("i64"), vec![sym("+"), sym("ri"), 1]],
                                        vec![sym("p_car"), sym("i64"), 0],
                                        vec![sym("p_cdr"), sym("i64"), 0]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("word"), 4],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("set!"),
                                                sym("p_car"),
                                                vec![
                                                    sym("loadx"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("sp")],
                                                    vec![sym("+"), sym("ri"), 1],
                                                    8,
                                                    40
                                                ]
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("p_cdr"),
                                                vec![
                                                    sym("loadx"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("sp")],
                                                    vec![sym("+"), sym("ri"), 2],
                                                    8,
                                                    40
                                                ]
                                            ],
                                            vec![sym("set!"), sym("next_i"), vec![sym("+"), sym("ri"), 3]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("next_i"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 32]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 24, sym("next_i")],
                                            vec![
                                                sym("store-rel"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("act")],
                                                224,
                                                vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 224], 1]
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 224, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 232, 0],
                                            vec![sym("call-void"), "rt_w2p_msg_free", sym("sp")]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("word"), 4],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("vc"),
                                                    sym("val"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("p_car"), 6],
                                                        vec![sym("true")],
                                                        vec![sym("i64->val"), sym("p_car")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("vd"),
                                                    sym("val"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("p_cdr"), 6],
                                                        vec![sym("true")],
                                                        vec![sym("i64->val"), sym("p_cdr")]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("vc"), sym("vd")], 1]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("and"), sym("word"), 7], 2],
                                        vec![sym("ret"), vec![sym("call"), "rt_acr_decode_local_down", sym("word")], 1]
                                    ],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("word"), 6],
                                            vec![sym("true")],
                                            vec![sym("i64->val"), sym("word")]
                                        ],
                                        1
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]],
                                vec![sym("m"), sym("i64"), 0],
                                vec![sym("mseq"), sym("i64"), 0]
                            ],
                            vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("inline_word"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 200]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("inline_word"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("word"), sym("i64"), vec![sym("xor"), sym("inline_word"), 3]]],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 200, 0],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("act")],
                                            168,
                                            vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168], 1]
                                        ],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("word"), 7], 0],
                                            vec![sym("ret"), vec![sym("i64->val"), sym("word")], 1]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("word"), 7], 2],
                                            vec![sym("ret"), vec![sym("call"), "rt_acr_decode_local_down", sym("word")], 1]
                                        ],
                                        vec![
                                            sym("ret"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("word"), 6],
                                                vec![sym("true")],
                                                vec![sym("i64->val"), sym("word")]
                                            ],
                                            1
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("m"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 72]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("m"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("detach"), sym("i64"), 1],
                                        vec![
                                            sym("immediate"),
                                            sym("i64"),
                                            vec![
                                                sym("and"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 16],
                                                vec![sym("shl"), 1, 59]
                                            ]
                                        ],
                                        vec![sym("word"), sym("i64"), 0],
                                        vec![sym("p_car"), sym("i64"), 0],
                                        vec![sym("p_cdr"), sym("i64"), 0]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("act")],
                                        168,
                                        vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168], 1]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("immediate"), 0],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("ri"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 24]],
                                                vec![sym("next_i"), sym("i64"), vec![sym("+"), sym("ri"), 1]]
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("word"),
                                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("m")], sym("ri"), 8, 40]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("word"), 4],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("set!"),
                                                        sym("p_car"),
                                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("m")], vec![sym("+"), sym("ri"), 1], 8, 40]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("p_cdr"),
                                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("m")], vec![sym("+"), sym("ri"), 2], 8, 40]
                                                    ],
                                                    vec![sym("set!"), sym("next_i"), vec![sym("+"), sym("ri"), 3]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("<"), sym("next_i"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 32]],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("end"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 32]],
                                                        vec![sym("j"), sym("i64"), sym("next_i")],
                                                        vec![sym("k"), sym("i64"), 0]
                                                    ],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("<"), sym("j"), sym("end")],
                                                        vec![
                                                            sym("set!"),
                                                            sym("j"),
                                                            vec![
                                                                sym("+"),
                                                                sym("j"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("=="), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("m")], sym("j"), 8, 40], 4],
                                                                    3,
                                                                    1
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                    ],
                                                    vec![
                                                        sym("store"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), sym("act")],
                                                        168,
                                                        vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168], sym("k")]
                                                    ],
                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 224, sym("k")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 24, sym("next_i")],
                                                    vec![sym("set!"), sym("detach"), 2]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("detach"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 0]]],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 72, sym("nxt")],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("nxt"), 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 80, 0]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("immediate"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("detach"), 2],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 232, sym("m")]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("detach"), 1],
                                                vec![sym("call-void"), "rt_w2p_msg_free", sym("m")]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("word"), 4],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("vc"),
                                                            sym("val"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), sym("p_car"), 6],
                                                                vec![sym("true")],
                                                                vec![sym("i64->val"), sym("p_car")]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("vd"),
                                                            sym("val"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), sym("p_cdr"), 6],
                                                                vec![sym("true")],
                                                                vec![sym("i64->val"), sym("p_cdr")]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("vc"), sym("vd")], 1]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("and"), sym("word"), 7], 2],
                                                vec![sym("ret"), vec![sym("call"), "rt_acr_decode_local_down", sym("word")], 1]
                                            ],
                                            vec![
                                                sym("ret"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("word"), 6],
                                                    vec![sym("true")],
                                                    vec![sym("i64->val"), sym("word")]
                                                ],
                                                1
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("mseq"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 152]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("m"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("is_green"), 0], vec![sym("=="), sym("dl_ns"), -1]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("call"), "rt_acr_try_recv_handoff", sym("act")], 0],
                                            vec![sym("continue")]
                                        ],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("mlk")]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("dl_ns"), 0], vec![sym("ret"), vec![None], 0]],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("now"), sym("i64"), 0]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("is_green"), 0],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("dl_ns"), -1],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("stc"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("load"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("i64->ptr"),
                                                                    vec![
                                                                        sym("+"),
                                                                        vec![
                                                                            sym("load"),
                                                                            sym("i64"),
                                                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896]],
                                                                            0
                                                                        ],
                                                                        48
                                                                    ]
                                                                ],
                                                                0
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("=="), sym("is_green"), 2],
                                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128], -1]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 128, 0],
                                                            vec![sym("ret"), vec![None], 0]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("dl_ns"), -1],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("is_green"), 2],
                                                            vec![
                                                                sym("set!"),
                                                                sym("dl_ns"),
                                                                vec![
                                                                    sym("call"),
                                                                    "rt_acr_dl_after",
                                                                    vec![sym("call"), "rt_acr_clock_now", sym("stc")],
                                                                    vec![sym("-"), -2, sym("dl_ns")]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("if"),
                                                                vec![
                                                                    sym(">="),
                                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("stc"), 126464]], 0],
                                                                    sym("dl_ns")
                                                                ],
                                                                vec![sym("ret"), vec![None], 0]
                                                            ],
                                                            vec![sym("set!"), sym("now"), vec![sym("call"), "rt_acr_clock_now", sym("stc")]],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("dl_ns")]],
                                                                vec![sym("ret"), vec![None], 0]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("dl_ns"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("now"), vec![sym("call"), "rt_w1s_now_ns"]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("dl_ns")]],
                                                        vec![sym("ret"), vec![None], 0]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("is_green"), 0],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                                    vec![
                                                        sym("w"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]], 0]
                                                    ],
                                                    vec![
                                                        sym("sched_rsp"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 40]
                                                    ],
                                                    vec![
                                                        sym("sched_tc"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("!="),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0],
                                                        0
                                                    ],
                                                    vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym(">"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]], 0],
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_cache"]], 0]
                                                    ],
                                                    vec![sym("call-void"), "rt_acr_park_evac"]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122928]], 0, 6],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122936]],
                                                    0,
                                                    sym("dl_ns")
                                                ],
                                                vec![
                                                    sym("call-void"),
                                                    "rt_acr_ctx_switch",
                                                    vec![sym("+"), sym("act"), 24],
                                                    sym("sched_rsp"),
                                                    sym("sched_tc")
                                                ],
                                                vec![sym("call-void"), "rt_acr_finish_handoff"],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 248], 0],
                                                    vec![sym("call-void"), "rt_acr_park_restore"]
                                                ],
                                                vec![sym("set!"), sym("tc0"), vec![sym("tc-load"), sym("base")]],
                                                vec![sym("set!"), sym("is_green"), 2]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("call-void"), "rt_acr_sim_release"],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("sp"), sym("i64"), 0]],
                                                    vec![
                                                        sym("while"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("<"), sym("sp"), 4096],
                                                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168], 0]
                                                        ],
                                                        vec![sym("set!"), sym("sp"), vec![sym("+"), sym("sp"), 1]]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), sym("sp"), 4096],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 120, 1],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym(">"), sym("dl_ns"), 0],
                                                                vec![
                                                                    sym("let*"),
                                                                    vec![
                                                                        vec![sym("rem"), sym("i64"), vec![sym("-"), sym("dl_ns"), sym("now")]],
                                                                        vec![sym("sec"), sym("i64"), vec![sym("udiv"), sym("rem"), 1000000000]],
                                                                        vec![sym("nsec"), sym("i64"), vec![sym("-"), sym("rem"), vec![sym("*"), sym("sec"), 1000000000]]],
                                                                        vec![sym("tsp"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]]
                                                                    ],
                                                                    vec![sym("store"), sym("i64"), sym("tsp"), 0, sym("sec")],
                                                                    vec![sym("store"), sym("i64"), sym("tsp"), 8, sym("nsec")],
                                                                    vec![
                                                                        sym("sys-void"),
                                                                        sym("futex"),
                                                                        vec![sym("+"), sym("act"), 152],
                                                                        128,
                                                                        sym("mseq"),
                                                                        sym("ts_i"),
                                                                        0,
                                                                        0
                                                                    ]
                                                                ],
                                                                vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("act"), 152], 128, sym("mseq"), 0, 0, 0]
                                                            ],
                                                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 120, 0]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("continue")]
                                ]
                            ],
                            vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("and"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 16],
                                        vec![sym("shl"), 1, 57]
                                    ],
                                    0
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("av"), sym("val"), vec![sym("call"), "rt_acr_mv_adopt", sym("m")]]],
                                    vec![sym("ret"), sym("av"), 1]
                                ]
                            ],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("mv"), sym("val")], vec![sym("ok"), sym("i64")]],
                                vec![sym("call"), "rt_wire_decode", sym("m")],
                                vec![sym("call-void"), "rt_w2p_msg_free", sym("m")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("tc1"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69720]], 0],
                                            0
                                        ],
                                        vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc1")]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("!="), sym("ok"), 0], vec![sym("ret"), sym("mv"), 1]]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![None], 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_self",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![
                        sym("nid"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                    ],
                    vec![
                        sym("lid"),
                        sym("i64"),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 0], 4294967295]
                    ],
                    vec![sym("raw"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("nid"), 32], sym("lid")]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 16]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0, 4168],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 8, sym("raw")],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_spawn",
            vec![vec![sym("fn"), sym("val")], vec![sym("args"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_spawn_err"]],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fn")], 7], 4],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_inited"]], 0],
                    0
                ],
                vec![sym("call-void"), "rt_acr_ensure_sched"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("fn_keep"), sym("val"), sym("fn")],
                    vec![sym("args_keep"), sym("val"), sym("args")],
                    vec![sym("lid"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_local_id"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("lid"), 0], vec![sym("u>="), sym("lid"), 4294967295]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_id_ovf"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("nid"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                        ],
                        vec![
                            sym("raw_pid"),
                            sym("i64"),
                            vec![sym("or"), vec![sym("shl"), sym("nid"), 32], vec![sym("and"), sym("lid"), 4294967295]]
                        ],
                        vec![sym("pid_p"), sym("i64"), vec![sym("call"), "rt_alloc", 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("pid_p"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pid_p")], 0, 4168],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pid_p")], 8, sym("raw_pid")],
                    vec![
                        sym("let"),
                        vec![vec![sym("pid_val"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("pid_p"), 5]]]],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("stag"), sym("i64")], vec![sym("sw0"), sym("i64")], vec![sym("sw1"), sym("i64")]],
                            vec![sym("call"), "rt_acr_sarg_try_inline", sym("args_keep")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("amsg"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym(">="), sym("stag"), 0],
                                            sym("stag"),
                                            vec![sym("call"), "rt_wire_encode", sym("args_keep"), 256]
                                        ]
                                    ],
                                    vec![
                                        sym("max_l"),
                                        sym("i64"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_max_live"]], 0]
                                    ],
                                    vec![
                                        sym("prev_l"),
                                        sym("i64"),
                                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_live_actors"]], 0, 1]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("prev_l"), sym("max_l")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("xadd"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_live_actors"]],
                                            0,
                                            -1
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u>"), sym("amsg"), 15],
                                            vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")]
                                        ],
                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_max_live"]],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("nw"),
                                            sym("i64"),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nworkers"]], 0]
                                        ],
                                        vec![
                                            sym("warr"),
                                            sym("i64"),
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("cur_w"),
                                            sym("i64"),
                                            vec![
                                                sym("load"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896]],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("widx"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("cur_w"), 0],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 72],
                                                0
                                            ]
                                        ],
                                        vec![sym("moff"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("cur_w"), 0], 152, 56]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym(">"), sym("nw"), 1],
                                            vec![
                                                sym("or"),
                                                vec![sym("=="), sym("cur_w"), 0],
                                                vec![sym(">="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 152], 64]
                                            ]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("s"),
                                                    sym("i64"),
                                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rr_seed"]], 0, 1]
                                                ],
                                                vec![sym("i1"), sym("i64"), vec![sym("urem"), sym("s"), sym("nw")]],
                                                vec![sym("h"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("s"), 2654435761], 16]],
                                                vec![
                                                    sym("i2"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("urem"),
                                                        vec![
                                                            sym("+"),
                                                            vec![sym("+"), sym("i1"), 1],
                                                            vec![sym("urem"), sym("h"), vec![sym("-"), sym("nw"), 1]]
                                                        ],
                                                        sym("nw")
                                                    ]
                                                ],
                                                vec![
                                                    sym("l1"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("load-acq"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("i1"), 192]]],
                                                        sym("moff")
                                                    ]
                                                ],
                                                vec![
                                                    sym("l2"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("load-acq"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("i2"), 192]]],
                                                        sym("moff")
                                                    ]
                                                ],
                                                vec![
                                                    sym("pick"),
                                                    sym("i64"),
                                                    vec![sym("if"), vec![sym("<="), sym("l1"), sym("l2")], sym("i1"), sym("i2")]
                                                ]
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("widx"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym("!="), sym("cur_w"), 0], vec![sym("=="), sym("pick"), sym("widx")]],
                                                    vec![sym("urem"), vec![sym("+"), sym("pick"), 1], sym("nw")],
                                                    sym("pick")
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("w"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("widx"), 192]]],
                                            vec![
                                                sym("stk_bytes"),
                                                sym("i64"),
                                                vec![
                                                    sym("load-acq"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_stack_bytes"]],
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("nur_bytes"),
                                                sym("i64"),
                                                vec![
                                                    sym("load-acq"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nursery_bytes"]],
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("slab"),
                                                sym("i64"),
                                                vec![
                                                    sym("load-acq"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_slab_enabled"]],
                                                    0
                                                ]
                                            ],
                                            vec![sym("stk"), sym("i64"), 0],
                                            vec![sym("tc"), sym("i64"), 0],
                                            vec![sym("ns0"), sym("i64"), 0],
                                            vec![sym("rb0"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("slab"), 0],
                                                vec![
                                                    sym(">"),
                                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_pool_cap"]], 0],
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("pk"), sym("i64"), 0]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<"), sym("pk"), sym("nw")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("pw"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("+"),
                                                                    sym("warr"),
                                                                    vec![sym("*"), vec![sym("urem"), vec![sym("+"), sym("widx"), sym("pk")], sym("nw")], 192]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym(">"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("pw")], 136], 0],
                                                            vec![
                                                                sym("let-mv"),
                                                                vec![
                                                                    vec![sym("ptc"), sym("i64")],
                                                                    vec![sym("psb"), sym("i64")],
                                                                    vec![sym("pns"), sym("i64")],
                                                                    vec![sym("prb"), sym("i64")]
                                                                ],
                                                                vec![sym("call"), "rt_acr_pool_pop", sym("pw"), sym("stk_bytes")],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("!="), sym("ptc"), 0],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![sym("set!"), sym("tc"), sym("ptc")],
                                                                        vec![sym("set!"), sym("stk"), sym("psb")],
                                                                        vec![sym("set!"), sym("ns0"), sym("pns")],
                                                                        vec![sym("set!"), sym("rb0"), sym("prb")],
                                                                        vec![sym("break")]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("pk"), vec![sym("+"), sym("pk"), 1]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("tc"), 0],
                                                vec![
                                                    sym("or"),
                                                    vec![sym("=="), sym("slab"), 0],
                                                    vec![
                                                        sym("<="),
                                                        sym("prev_l"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_cache"]], 0]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("let-mv"),
                                                vec![
                                                    vec![sym("astk"), sym("i64")],
                                                    vec![sym("atc"), sym("i64")],
                                                    vec![sym("ans"), sym("i64")],
                                                    vec![sym("arb"), sym("i64")]
                                                ],
                                                vec![sym("call"), "rt_acr_alloc_actor_region"],
                                                vec![sym("set!"), sym("stk"), sym("astk")],
                                                vec![sym("set!"), sym("tc"), sym("atc")],
                                                vec![sym("set!"), sym("ns0"), sym("ans")],
                                                vec![sym("set!"), sym("rb0"), sym("arb")],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("stk"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("xadd"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_live_actors"]],
                                                            0,
                                                            -1
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("u>"), sym("amsg"), 15],
                                                            vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")]
                                                        ],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_spawn_err"]],
                                                        vec![sym("ret"), vec![None]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("slab"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("ns0"), vec![sym("+"), sym("tc"), 123008]],
                                                vec![sym("set!"), sym("rb0"), vec![sym("+"), sym("ns0"), sym("nur_bytes")]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("call"), "rt_acr_fn_needs_tc", sym("fn_keep")], 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("tc"), vec![sym("call"), "rt_acr_tc_fresh"]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("tc"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("call-void"),
                                                                "rt_acr_free_actor_region",
                                                                sym("stk"),
                                                                0,
                                                                sym("ns0"),
                                                                sym("rb0"),
                                                                sym("stk_bytes")
                                                            ],
                                                            vec![
                                                                sym("xadd"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_live_actors"]],
                                                                0,
                                                                -1
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("u>"), sym("amsg"), 15],
                                                                vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")]
                                                            ],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_spawn_err"]],
                                                            vec![sym("ret"), vec![None]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("c_fn"), sym("val"), sym("fn_keep")],
                                                vec![sym("cap_b"), sym("i64"), 0],
                                                vec![sym("cap_bump"), sym("i64"), 0],
                                                vec![sym("cap_e"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("=="), sym("slab"), 0], vec![sym("!="), sym("tc"), 0]],
                                                vec![
                                                    sym("let-mv"),
                                                    vec![
                                                        vec![sym("cf"), sym("val")],
                                                        vec![sym("cb"), sym("i64")],
                                                        vec![sym("cbump"), sym("i64")],
                                                        vec![sym("ce"), sym("i64")]
                                                    ],
                                                    vec![sym("call"), "rt_w2p_copy_capture", sym("fn_keep"), sym("tc")],
                                                    vec![sym("set!"), sym("c_fn"), sym("cf")],
                                                    vec![sym("set!"), sym("cap_b"), sym("cb")],
                                                    vec![sym("set!"), sym("cap_bump"), sym("cbump")],
                                                    vec![sym("set!"), sym("cap_e"), sym("ce")]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("act"),
                                                        sym("i64"),
                                                        vec![sym("if"), vec![sym("<"), sym("cap_b"), 0], 0, vec![sym("call"), "rt_acr_desc_alloc"]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("act"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("tc"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                                                                vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                                                                vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                                                                vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                                                                vec![sym("if"), vec![sym("!="), sym("slab"), 0], vec![sym("call-void"), "rt_acr_tc_put", sym("tc")]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym(">"), sym("cap_b"), 0],
                                                            vec![sym("sys-void"), sym("munmap"), sym("cap_b"), vec![sym("-"), sym("cap_e"), sym("cap_b")]]
                                                        ],
                                                        vec![
                                                            sym("call-void"),
                                                            "rt_acr_free_actor_region",
                                                            sym("stk"),
                                                            sym("tc"),
                                                            sym("ns0"),
                                                            sym("rb0"),
                                                            sym("stk_bytes")
                                                        ],
                                                        vec![
                                                            sym("xadd"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_live_actors"]],
                                                            0,
                                                            -1
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("u>"), sym("amsg"), 15],
                                                            vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<"), sym("cap_b"), 0],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_cap_err"]],
                                                            vec![sym("call-void"), "rt_gc_oom"]
                                                        ],
                                                        vec![sym("ret"), vec![None]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("cap_b"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tc")]]],
                                                        vec![sym("store"), sym("i64"), sym("tp"), 40, sym("cap_b")],
                                                        vec![sym("store"), sym("i64"), sym("tp"), 48, sym("cap_e")],
                                                        vec![sym("store"), sym("i64"), sym("tp"), 56, sym("cap_bump")],
                                                        vec![sym("store"), sym("i64"), sym("tp"), 64, 0],
                                                        vec![sym("store"), sym("i64"), sym("tp"), 72, 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u>"), sym("amsg"), 15],
                                                    vec![sym("set!"), sym("amsg"), vec![sym("call"), "rt_acr_sarg_compact", sym("amsg")]]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]]],
                                                    vec![sym("store"), sym("i64"), sym("ap"), 0, sym("lid")],
                                                    vec![sym("store"), sym("i64"), sym("ap"), 8, sym("widx")],
                                                    vec![sym("store"), sym("i64"), sym("ap"), 16, 0],
                                                    vec![sym("store"), sym("i64"), sym("ap"), 32, sym("tc")],
                                                    vec![sym("store"), sym("i64"), sym("ap"), 40, sym("stk")],
                                                    vec![sym("store"), sym("i64"), sym("ap"), 48, sym("stk_bytes")],
                                                    vec![sym("store-rel"), sym("i64"), sym("ap"), 88, 1],
                                                    vec![sym("store"), sym("val"), sym("ap"), 104, sym("c_fn")],
                                                    vec![sym("store"), sym("i64"), sym("ap"), 112, sym("amsg")],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("and"), vec![sym("!="), sym("amsg"), 0], vec![sym("u<="), sym("amsg"), 15]],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("store"), sym("i64"), sym("ap"), 224, sym("sw0")],
                                                            vec![sym("store"), sym("i64"), sym("ap"), 232, sym("sw1")]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("slab"), 0],
                                                        vec![sym("store"), sym("i64"), sym("ap"), 24, 0],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![
                                                                    sym("srsp"),
                                                                    sym("i64"),
                                                                    vec![sym("call"), "rt_acr_init_tc", sym("act"), sym("w"), sym("ns0"), sym("rb0")]
                                                                ]
                                                            ],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 24, sym("srsp")]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("cur_w"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("old_cached"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 104]
                                                            ]
                                                        ],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 208, 2],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 104, sym("act")],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 112, sym("lid")],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("old_cached"), 0],
                                                            vec![sym("call-void"), "rt_acr_desc_release", sym("old_cached")]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56, 1],
                                                vec![sym("call-void"), "rt_acr_tbl_insert", sym("act")],
                                                vec![sym("call-void"), "rt_spin_lock", sym("w")],
                                                vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("act")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("sim_main"),
                                                            sym("b1"),
                                                            vec![
                                                                sym("and"),
                                                                vec![
                                                                    sym("!="),
                                                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_seed"]], 0],
                                                                    0
                                                                ],
                                                                vec![
                                                                    sym("=="),
                                                                    vec![
                                                                        sym("load"),
                                                                        sym("i64"),
                                                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122888]],
                                                                        0
                                                                    ],
                                                                    0
                                                                ],
                                                                vec![
                                                                    sym("=="),
                                                                    vec![
                                                                        sym("load-acq"),
                                                                        sym("i64"),
                                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_started"]],
                                                                        0
                                                                    ],
                                                                    0
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("queued"),
                                                            sym("b1"),
                                                            vec![
                                                                sym("!="),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8],
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("wake"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("or"), sym("sim_main"), vec![sym("=="), sym("w"), sym("cur_w")]],
                                                                    0,
                                                                    vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("wake"), 0],
                                                            vec![sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("wake")]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("or"), sym("queued"), vec![sym("=="), sym("wake"), 0]],
                                                            vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("ret"), sym("pid_val")]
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
        vec![
            sym("routine"),
            "rt_acr_send",
            vec![vec![sym("pid"), sym("val")], vec![sym("msg"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pid")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 0],
                                248
                            ],
                            72
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_not_pid"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("raw_pid"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                                0
                            ],
                            0
                        ],
                        vec![sym("call-void"), "rt_w2p_enter_multicore"]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("cur_tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                            vec![
                                sym("cur_act"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122888]], 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("cur_act"), 0], vec![sym("call"), "rt_acr_current_actor"]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("dst_node"), sym("i64"), vec![sym("shr"), sym("raw_pid"), 32]],
                                vec![sym("dst_local"), sym("i64"), vec![sym("and"), sym("raw_pid"), 4294967295]],
                                vec![
                                    sym("my_node"),
                                    sym("i64"),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("dst_node"), sym("my_node")],
                                    vec![sym("!="), sym("dst_node"), 0]
                                ],
                                vec![sym("tailcall"), "rt_acr_node_send_remote", sym("raw_pid"), sym("dst_node"), sym("msg")]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("mw"), sym("i64"), vec![sym("val->i64"), sym("msg")]],
                                    vec![sym("pair_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                    vec![sym("imm"), sym("i64"), 1],
                                    vec![sym("enc"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("and"), sym("mw"), 7], 0],
                                    vec![sym("set!"), sym("enc"), sym("mw")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("true_w"), sym("i64"), vec![sym("val->i64"), vec![sym("true")]]]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("=="), vec![sym("and"), sym("mw"), 7], 3],
                                                vec![sym("=="), sym("mw"), 7],
                                                vec![sym("=="), sym("mw"), sym("true_w")]
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("enc"),
                                                vec![sym("if"), vec![sym("=="), sym("mw"), sym("true_w")], 6, sym("mw")]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("imm"), 0],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), vec![sym("and"), sym("mw"), 7], 1],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("cw"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("mw"), 1]], 8]
                                                            ],
                                                            vec![
                                                                sym("dw"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("mw"), 1]], 16]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("=="), vec![sym("and"), sym("cw"), 7], 0],
                                                                    vec![sym("=="), vec![sym("and"), sym("cw"), 7], 3],
                                                                    vec![sym("=="), sym("cw"), 7],
                                                                    vec![sym("=="), sym("cw"), sym("true_w")]
                                                                ],
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("=="), vec![sym("and"), sym("dw"), 7], 0],
                                                                    vec![sym("=="), vec![sym("and"), sym("dw"), 7], 3],
                                                                    vec![sym("=="), sym("dw"), 7],
                                                                    vec![sym("=="), sym("dw"), sym("true_w")]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("progn"),
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), sym("pair_buf")],
                                                                    0,
                                                                    vec![sym("if"), vec![sym("=="), sym("cw"), sym("true_w")], 6, sym("cw")]
                                                                ],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), sym("pair_buf")],
                                                                    8,
                                                                    vec![sym("if"), vec![sym("=="), sym("dw"), sym("true_w")], 6, sym("dw")]
                                                                ],
                                                                vec![sym("set!"), sym("imm"), 2],
                                                                vec![sym("set!"), sym("enc"), sym("pair_buf")]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("imm"), 0],
                                                    vec![sym("set!"), sym("enc"), vec![sym("call"), "rt_wire_encode", sym("msg"), 256]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("is_main"), sym("b1"), vec![sym("=="), sym("dst_local"), 1]],
                                        vec![
                                            sym("ac"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("not"), sym("is_main")], vec![sym("!="), sym("cur_act"), 0]],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122944]], 0],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("ac_hit"),
                                            sym("b1"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("ac"), 0],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122952]], 0],
                                                    sym("dst_local")
                                                ],
                                                vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ac")], 88], 0]
                                            ]
                                        ],
                                        vec![
                                            sym("cur_w"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("not"), sym("is_main")],
                                                    vec![sym("not"), sym("ac_hit")],
                                                    vec![sym("!="), sym("cur_act"), 0]
                                                ],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122896]], 0],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("wc"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("cur_w"), 0],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 104],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("wc_hit"),
                                            sym("b1"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("wc"), 0],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 112],
                                                    sym("dst_local")
                                                ],
                                                vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("wc")], 88], 0]
                                            ]
                                        ],
                                        vec![sym("cache_hit"), sym("b1"), vec![sym("or"), sym("ac_hit"), sym("wc_hit")]],
                                        vec![
                                            sym("act"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                sym("is_main"),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_main_act"]], 0],
                                                vec![
                                                    sym("if"),
                                                    sym("ac_hit"),
                                                    sym("ac"),
                                                    vec![sym("if"), sym("wc_hit"), sym("wc"), vec![sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("dres"), sym("i64"), 0]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("act"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("set!"),
                                                sym("dres"),
                                                vec![sym("call"), "rt_acr_deliver_msg", sym("act"), sym("enc"), sym("imm")]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym("not"), sym("is_main")], vec![sym("not"), sym("cache_hit")]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("cur_act"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("old_ac"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122944]], 0]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122944]],
                                                            0,
                                                            sym("act")
                                                        ],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("cur_tc"), 122952]],
                                                            0,
                                                            sym("dst_local")
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("old_ac"), 0],
                                                            vec![sym("call-void"), "rt_acr_desc_release", sym("old_ac")]
                                                        ]
                                                    ],
                                                    vec![sym("call-void"), "rt_acr_desc_release", sym("act")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("<="), sym("dres"), 0], vec![sym("=="), sym("imm"), 0]],
                                        vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("dres"), -2],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("dres"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_mbox_full"]],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![sym("ret"), sym("msg")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mv_detach",
            vec![vec![sym("msg"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("mw"), sym("i64"), vec![sym("val->i64"), sym("msg")]]],
                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("mw"), 7], 5], vec![sym("ret"), 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("-"), sym("mw"), 5]],
                        vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0]],
                        vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 255]],
                        vec![sym("totb"), sym("i64"), vec![sym("shr"), sym("hdr"), 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("and"), vec![sym("!="), sym("sub"), 136], vec![sym("!="), sym("sub"), 56]],
                            vec![sym("u<"), sym("totb"), 65536],
                            vec![sym("u>"), sym("totb"), 268435472],
                            vec![
                                sym("!="),
                                sym("totb"),
                                vec![
                                    sym("+"),
                                    16,
                                    vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8], 3]
                                ]
                            ]
                        ],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                            vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                            vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                            vec![sym("ob"), sym("i64"), vec![sym("tc-load"), sym("old-bump")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("not"),
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("ns"), 0],
                                        vec![sym("u>="), sym("obj"), sym("ns")],
                                        vec![sym("u<="), vec![sym("+"), sym("obj"), sym("totb")], sym("ne")]
                                    ],
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("os"), 0],
                                        vec![sym("u>="), sym("obj"), sym("os")],
                                        vec![sym("u<="), vec![sym("+"), sym("obj"), sym("totb")], sym("ob")]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("a"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("arch-id")], 1],
                                    vec![sym("and"), vec![sym("+"), sym("obj"), 16399], -16384],
                                    vec![sym("and"), vec![sym("+"), sym("obj"), 4111], -4096]
                                ]
                            ],
                            vec![
                                sym("b"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("arch-id")], 1],
                                    vec![sym("and"), vec![sym("+"), sym("obj"), sym("totb")], -16384],
                                    vec![sym("and"), vec![sym("+"), sym("obj"), sym("totb")], -4096]
                                ]
                            ],
                            vec![sym("len"), sym("i64"), vec![sym("-"), sym("b"), sym("a")]],
                            vec![sym("h"), sym("i64"), vec![sym("-"), sym("a"), sym("obj")]],
                            vec![sym("tl"), sym("i64"), vec![sym("-"), vec![sym("+"), sym("obj"), sym("totb")], sym("b")]],
                            vec![
                                sym("tok"),
                                sym("i64"),
                                vec![sym("call"), "rt_w2p_msg_alloc", vec![sym("+"), 40, vec![sym("+"), sym("h"), sym("tl")]]]
                            ],
                            vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                            vec![
                                sym("pinned"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("os"), 0],
                                        vec![sym("u>="), sym("obj"), sym("os")],
                                        vec![sym("u<="), vec![sym("+"), sym("obj"), sym("totb")], vec![sym("tc-load"), sym("old-bump")]],
                                        vec![sym("=="), vec![sym("and"), vec![sym("tc-load"), sym("old-alt-start")], 1], 0]
                                    ],
                                    0,
                                    1
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("tok"), 0], vec![sym("ret"), 0]],
                        vec![
                            sym("let"),
                            vec![vec![sym("pg"), sym("i64"), -1]],
                            vec![
                                sym("impl"),
                                vec![
                                    sym("x86-64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("call"), "rt_acr_mv_pin_ok", sym("pinned")], 0],
                                        vec![
                                            sym("set!"),
                                            sym("pg"),
                                            vec![sym("call"), "rt_acr_sys_mremap", sym("a"), sym("len"), sym("len"), 5, 0]
                                        ]
                                    ]
                                ],
                                vec![sym("portable"), vec![sym("set!"), sym("pg"), -1]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("<="), sym("pg"), 0],
                                    vec![sym("u>"), sym("pg"), -4096],
                                    vec![sym("!="), vec![sym("and"), sym("pg"), 4095], 0]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("pg"), vec![sym("sys"), sym("mmap"), 0, sym("len"), 3, 34, -1, 0]],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<="), sym("pg"), 0], vec![sym("u>"), sym("pg"), -4096]],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_w2p_msg_free", sym("tok")], vec![sym("ret"), 0]]
                                    ],
                                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("pg")], vec![sym("i64->ptr"), sym("a")], sym("len")],
                                    vec![sym("call-void"), "rt_acr_madvise_inward", sym("a"), sym("b")]
                                ]
                            ],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tok"), 64]],
                                vec![sym("i64->ptr"), sym("obj")],
                                sym("h")
                            ],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("tok"), 64], sym("h")]],
                                vec![sym("i64->ptr"), sym("b")],
                                sym("tl")
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("obj")],
                                0,
                                vec![sym("or"), 4096, sym("sub")]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8, 0],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("obj")],
                                16,
                                vec![sym("or"), vec![sym("shl"), vec![sym("-"), sym("totb"), 16], 8], 16]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tok")], 16, vec![sym("shl"), 1, 57]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tok")], 24, sym("pg")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tok")], 32, sym("len")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tok")], 40, sym("h")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tok")], 48, sym("tl")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tok")], 56, sym("totb")],
                            vec![sym("ret"), sym("tok")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mv_drop",
            vec![vec![sym("m"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("pg"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 24]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("pg"), 0],
                    vec![
                        sym("sys-void"),
                        sym("munmap"),
                        sym("pg"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 32]
                    ]
                ]
            ],
            vec![sym("tailcall"), "rt_w2p_msg_free", sym("m")]
        ],
        vec![
            sym("routine"),
            "rt_acr_mv_pin_ok",
            vec![vec![sym("pinned"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("pinned"), 0], vec![sym("ret"), 1]],
            vec![
                sym("if"),
                vec![
                    sym("<="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_mv_pin_budget"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("ret"),
                vec![
                    sym("if"),
                    vec![
                        sym(">"),
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_mv_pin_budget"]],
                            0,
                            -1
                        ],
                        0
                    ],
                    1,
                    0
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mv_old_bump",
            vec![vec![sym("sz0"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("u>"), sym("sz0"), 536870912], vec![sym("ret"), 0]],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("sz"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("sz0"), 0],
                            8,
                            vec![sym("and"), vec![sym("+"), sym("sz0"), 7], -8]
                        ]
                    ],
                    vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("os"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("alt_s"), sym("i64"), vec![sym("tc-load"), sym("old-alt-start")]],
                            vec![sym("alt_e"), sym("i64"), vec![sym("tc-load"), sym("old-alt-end")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("alt_s"), 1], 0],
                            vec![sym("call-void"), "rt_w1s_ring_leave", 0, 0],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("alt_s"), 0], vec![sym("u>"), sym("alt_e"), sym("alt_s")]],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]],
                                    vec![sym("tc-store"), sym("old-alt-start"), 0],
                                    vec![sym("tc-store"), sym("old-alt-end"), 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("nsz"), sym("i64"), vec![sym("tc-load"), sym("nursery-size")]],
                                vec![
                                    sym("base_sz"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("u>"), sym("nsz"), 1048576], sym("nsz"), 1048576]
                                ],
                                vec![sym("need_sz"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("sz"), 4095], -4096]],
                                vec![
                                    sym("isz"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("u<"), sym("base_sz"), sym("need_sz")], sym("need_sz"), sym("base_sz")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("call"), "rt_w1s_old_try_init", sym("isz")], 0],
                                vec![sym("ret"), 0]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("ob"), sym("i64"), vec![sym("tc-load"), sym("old-bump")]],
                        vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), vec![sym("+"), sym("ob"), sym("sz")], sym("oe")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                vec![sym("os1"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                                vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                                vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]],
                                vec![
                                    sym("used_n"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym("u>="), sym("cur_hp"), sym("ns")]],
                                        vec![sym("-"), sym("cur_hp"), sym("ns")],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("old_used"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("u>="), sym("ob"), sym("os1")], vec![sym("-"), sym("ob"), sym("os1")], 0]
                                ],
                                vec![
                                    sym("need0"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("+"), vec![sym("+"), sym("old_used"), sym("used_n")], sym("sz")], 4096]
                                ],
                                vec![sym("min_sz"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("need0"), 4095], -4096]]
                            ],
                            vec![sym("if"), vec![sym("u>"), sym("min_sz"), 4294967296], vec![sym("ret"), 0]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), vec![sym("and"), vec![sym("tc-load"), sym("old-alt-start")], 1], 0],
                                    vec![sym("u>"), sym("min_sz"), 1073741824]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("pm"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("min_sz"), 3, 34, -1, 0]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<="), sym("pm"), 0], vec![sym("u>"), sym("pm"), -4096]],
                                        vec![sym("ret"), 0]
                                    ],
                                    vec![sym("sys-void"), sym("munmap"), sym("pm"), sym("min_sz")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0],
                                    2
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]],
                                        vec![
                                            sym("sbhp"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>"), sym("cur_hp"), sym("sbhp")],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("used"), sym("i64"), vec![sym("-"), sym("cur_hp"), sym("sbhp")]],
                                                vec![
                                                    sym("mlft"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u>"), sym("used"), sym("mlft")],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0, 0],
                                                    vec![sym("ret"), 0]
                                                ]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]],
                                                0,
                                                vec![sym("-"), sym("mlft"), sym("used")]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]],
                                                0,
                                                sym("cur_hp")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("orig_hl"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]], 0]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("!="), sym("orig_hl"), 0], vec![sym("hl-set"), sym("orig_hl")]]
                                    ]
                                ]
                            ],
                            vec![sym("tc-store"), sym("is-major"), sym("sz")],
                            vec![sym("call-void"), "rt_gc_entry"],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0],
                                    2
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("nhp"), sym("i64"), vec![sym("hp-get")]],
                                        vec![sym("nhl"), sym("i64"), vec![sym("hl-get")]],
                                        vec![
                                            sym("mlft2"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                        ],
                                        vec![
                                            sym("avail2"),
                                            sym("i64"),
                                            vec![sym("if"), vec![sym("u>="), sym("nhl"), sym("nhp")], vec![sym("-"), sym("nhl"), sym("nhp")], 0]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]], 0, sym("nhl")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0, sym("nhp")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 416]], 0, sym("nhp")],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("mlft2"), sym("avail2")],
                                        vec![sym("hl-set"), vec![sym("+"), sym("nhp"), sym("mlft2")]]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("ob"), vec![sym("tc-load"), sym("old-bump")]],
                            vec![sym("set!"), sym("oe"), vec![sym("tc-load"), sym("old-end")]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("old-start")], 0],
                                    vec![sym("u>"), vec![sym("+"), sym("ob"), sym("sz")], sym("oe")]
                                ],
                                vec![sym("ret"), 0]
                            ]
                        ]
                    ],
                    vec![sym("tc-store"), sym("old-bump"), vec![sym("+"), sym("ob"), sym("sz")]],
                    vec![
                        sym("tc-store"),
                        sym("gc-bytes-alloc"),
                        vec![sym("+"), vec![sym("tc-load"), sym("gc-bytes-alloc")], sym("sz")]
                    ],
                    vec![sym("ret"), sym("ob")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_mv_adopt",
            vec![vec![sym("m"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![sym("pg"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 24]],
                    vec![sym("len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 32]],
                    vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 40]],
                    vec![sym("tl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 48]],
                    vec![sym("totb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 56]],
                    vec![
                        sym("al"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("totb"), 4194304],
                            2097152,
                            vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096]
                        ]
                    ],
                    vec![sym("sz"), sym("i64"), vec![sym("+"), sym("totb"), sym("al")]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, sym("pg")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, sym("len")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65504]], 0, sym("m")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65512]],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 8]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("i64"), vec![sym("call"), "rt_acr_mv_old_bump", sym("sz")]]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65504]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65512]], 0, 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("p"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_acr_mv_drop", sym("m")],
                            vec![sym("call-void"), "rt_gc_oom"],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("q2"),
                                sym("i64"),
                                vec![
                                    sym("+"),
                                    sym("p"),
                                    vec![
                                        sym("and"),
                                        vec![sym("-"), vec![sym("-"), sym("pg"), sym("h")], sym("p")],
                                        vec![sym("-"), sym("al"), 1]
                                    ]
                                ]
                            ],
                            vec![sym("dst"), sym("i64"), vec![sym("+"), sym("q2"), sym("h")]],
                            vec![sym("gap"), sym("i64"), vec![sym("-"), sym("q2"), sym("p")]],
                            vec![
                                sym("tail"),
                                sym("i64"),
                                vec![sym("-"), vec![sym("+"), sym("p"), sym("sz")], vec![sym("+"), sym("q2"), sym("totb")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("gap"), 0],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("p")],
                                0,
                                vec![sym("or"), vec![sym("shl"), sym("gap"), 8], 16]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("tail"), 0],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("q2"), sym("totb")]],
                                0,
                                vec![sym("or"), vec![sym("shl"), sym("tail"), 8], 16]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("=="),
                                            vec![
                                                sym("call"),
                                                "rt_acr_mv_pin_ok",
                                                vec![sym("and"), vec![sym("tc-load"), sym("old-alt-start")], 1]
                                            ],
                                            0
                                        ],
                                        -22,
                                        vec![sym("call"), "rt_acr_sys_mremap", sym("pg"), sym("len"), sym("len"), 3, sym("dst")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("rc"), sym("dst")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 24, 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("rc"), -22],
                                            vec![sym("!="), sym("rc"), -1],
                                            vec![sym("!="), sym("rc"), -38],
                                            vec![sym("!="), sym("rc"), -13]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("rr"),
                                                    sym("i64"),
                                                    vec![sym("sys"), sym("mmap"), sym("dst"), sym("len"), 3, 1048610, -1, 0]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("rr"), sym("dst")],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("and"), vec![sym(">"), sym("rr"), 0], vec![sym("u<="), sym("rr"), -4096]],
                                                        vec![sym("sys-void"), sym("munmap"), sym("rr"), sym("len")]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), vec![sym("and"), vec![sym("tc-load"), sym("old-alt-start")], 1], 0],
                                                        vec![
                                                            sym("call-void"),
                                                            "rt_w1s_ring_leave",
                                                            vec![sym("tc-load"), sym("old-start")],
                                                            vec![sym("tc-load"), sym("old-end")]
                                                        ]
                                                    ],
                                                    vec![sym("call-void"), "rt_acr_mv_drop", sym("m")],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("=="), sym("rc"), -12], vec![sym("=="), sym("rr"), -12]],
                                                        vec![sym("call-void"), "rt_gc_oom"],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_mv_remap"]]
                                                    ],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("dst")], vec![sym("i64->ptr"), sym("pg")], sym("len")]
                                ]
                            ]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), sym("q2")],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("m"), 64]],
                            sym("h")
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("len")]],
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("m"), 64], sym("h")]],
                            sym("tl")
                        ],
                        vec![sym("call-void"), "rt_acr_mv_drop", sym("m")],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("q2"), 5]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_send_move",
            vec![vec![sym("pid"), sym("val")], vec![sym("msg"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pid")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 0],
                                248
                            ],
                            72
                        ]
                    ],
                    vec![sym("tailcall"), "rt_acr_send", sym("pid"), sym("msg")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("raw_pid"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 8]
                        ],
                        vec![sym("dst_node"), sym("i64"), vec![sym("shr"), sym("raw_pid"), 32]],
                        vec![
                            sym("my_node"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("dst_node"), sym("my_node")],
                            vec![sym("!="), sym("dst_node"), 0]
                        ],
                        vec![sym("tailcall"), "rt_acr_send", sym("pid"), sym("msg")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                                0
                            ],
                            0
                        ],
                        vec![sym("call-void"), "rt_w2p_enter_multicore"]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("tc-load"), sym("base")]], 122888],
                            0
                        ],
                        vec![sym("call"), "rt_acr_current_actor"]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("tok"), sym("i64"), vec![sym("call"), "rt_acr_mv_detach", sym("msg")]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tok"), 0],
                            vec![sym("tailcall"), "rt_acr_send", sym("pid"), sym("msg")]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("dst_local"), sym("i64"), vec![sym("and"), sym("raw_pid"), 4294967295]],
                                vec![sym("is_main"), sym("b1"), vec![sym("=="), sym("dst_local"), 1]],
                                vec![
                                    sym("act"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        sym("is_main"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_main_act"]], 0],
                                        vec![sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]
                                    ]
                                ],
                                vec![sym("dres"), sym("i64"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("act"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("dres"), vec![sym("call"), "rt_acr_deliver_msg", sym("act"), sym("tok"), 0]],
                                    vec![
                                        sym("if"),
                                        vec![sym("not"), sym("is_main")],
                                        vec![sym("call-void"), "rt_acr_desc_release", sym("act")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("dres"), 0],
                                vec![sym("call-void"), "rt_acr_mv_drop", sym("tok")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("dres"), -2],
                                vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("dres"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_mbox_full"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![sym("ret"), sym("msg")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_recv_vec_kind",
            vec![vec![sym("ms"), sym("val")], vec![sym("sub"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![
                    vec![sym("wm"), sym("i64"), vec![sym("val->i64"), sym("ms")]],
                    vec![sym("v"), sym("val"), vec![None]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wm"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("wm"), 0],
                    vec![sym("set!"), sym("v"), vec![sym("call"), "rt_acr_recv"]],
                    vec![
                        sym("let"),
                        vec![vec![sym("r"), sym("val"), vec![sym("call"), "rt_acr_recv_timeout", sym("ms")]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("val->i64"), sym("r")], 7],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_mv_timeout"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("v"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("r")], 1]],
                                16
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("vw"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("vw"), 7], 5],
                            vec![
                                sym("!="),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("vw"), 5]], 0],
                                    255
                                ],
                                sym("sub")
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_mv_kind"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_recv_i64_vec",
            vec![vec![sym("ms"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_acr_recv_vec_kind", sym("ms"), 136]
        ],
        vec![
            sym("routine"),
            "rt_acr_recv_f64_vec",
            vec![vec![sym("ms"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_acr_recv_vec_kind", sym("ms"), 56]
        ],
        vec![
            sym("routine"),
            "rt_acr_recv_slow",
            None,
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let-mv"),
                vec![vec![sym("mv"), sym("val")], vec![sym("ok"), sym("i64")]],
                vec![sym("call"), "rt_acr_recv_mbox_impl", -1],
                vec![sym("ret"), sym("mv")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_recv",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("st"), sym("val"), vec![sym("tc-load"), sym("root-stash")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("st")], 7], 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hd"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("st")], 1]],
                                    8
                                ]
                            ],
                            vec![
                                sym("tl"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("st")], 1]],
                                    16
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("hd")], 7], 1],
                            vec![sym("tailcall"), "rt_w2p_err_type_val"]
                        ],
                        vec![sym("tc-store"), sym("root-stash"), sym("tl")],
                        vec![
                            sym("ret"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("hd")], 1]],
                                8
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("act"), 0],
                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("hw"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122960]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("hw"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("word"), sym("i64"), vec![sym("xor"), sym("hw"), 3]]],
                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122960]], 0, 0],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("and"), sym("word"), 7], 0],
                                        vec![sym("ret"), vec![sym("i64->val"), sym("word")]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("and"), sym("word"), 7], 2],
                                        vec![sym("ret"), vec![sym("call"), "rt_acr_decode_local_down", sym("word")]]
                                    ],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("word"), 6],
                                            vec![sym("true")],
                                            vec![sym("i64->val"), sym("word")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 232], 0],
                                vec![
                                    sym("<="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_attached"]], 0],
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tc_cache"]], 0]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 1], 0],
                                    vec![sym("call-void"), "rt_spin_lock", sym("mlk")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0],
                                        vec![sym("tailcall"), "rt_acr_recv_slow"]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("iw"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 200]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("iw"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("word"), sym("i64"), vec![sym("xor"), sym("iw"), 3]]],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 200, 0],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("act")],
                                                168,
                                                vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 168], 1]
                                            ],
                                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("and"), sym("word"), 7], 0],
                                                vec![sym("ret"), vec![sym("i64->val"), sym("word")]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("and"), sym("word"), 7], 2],
                                                vec![sym("ret"), vec![sym("call"), "rt_acr_decode_local_down", sym("word")]]
                                            ],
                                            vec![
                                                sym("ret"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("word"), 6],
                                                    vec![sym("true")],
                                                    vec![sym("i64->val"), sym("word")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 72], 0],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("w"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]], 0]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("w"), 0],
                                                vec![sym("<"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 120], 64],
                                                vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80], 0]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("next"), sym("i64"), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("next"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![sym("nsp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("next")], 24]],
                                                            vec![sym("ntc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("next")], 32]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("and"), vec![sym("!="), sym("nsp"), 0], vec![sym("!="), sym("ntc"), 0]],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("streak"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 120]]],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 122896]],
                                                                    0,
                                                                    sym("w")
                                                                ],
                                                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 16, 4],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("next")], 16, 1],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 122912]], 0, 0],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 122928]], 0, 0],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("next")], 192], 2],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ntc"), 122880]], 0, 0]
                                                                ],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 88, sym("next")],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 96, sym("act")],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), sym("w")],
                                                                    120,
                                                                    vec![sym("+"), sym("streak"), 1]
                                                                ],
                                                                vec![sym("call-void"), "rt_acr_ctx_switch", vec![sym("+"), sym("act"), 24], sym("nsp"), sym("ntc")],
                                                                vec![
                                                                    sym("let*"),
                                                                    vec![
                                                                        vec![sym("tc2"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                                                        vec![
                                                                            sym("w2"),
                                                                            sym("i64"),
                                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc2"), 122896]], 0]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("!="), sym("w2"), 0],
                                                                        vec![
                                                                            sym("let"),
                                                                            vec![vec![sym("prev"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w2")], 96]]],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("!="), sym("prev"), 0],
                                                                                vec![
                                                                                    sym("progn"),
                                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w2")], 96, 0],
                                                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 64, 0]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                                                                        vec![
                                                                            sym("let"),
                                                                            vec![
                                                                                vec![
                                                                                    sym("hw2"),
                                                                                    sym("i64"),
                                                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc2"), 122960]], 0]
                                                                                ]
                                                                            ],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("!="), sym("hw2"), 0],
                                                                                vec![
                                                                                    sym("let"),
                                                                                    vec![vec![sym("word2"), sym("i64"), vec![sym("xor"), sym("hw2"), 3]]],
                                                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc2"), 122960]], 0, 0],
                                                                                    vec![
                                                                                        sym("if"),
                                                                                        vec![sym("=="), vec![sym("and"), sym("word2"), 7], 0],
                                                                                        vec![sym("ret"), vec![sym("i64->val"), sym("word2")]]
                                                                                    ],
                                                                                    vec![
                                                                                        sym("if"),
                                                                                        vec![sym("=="), vec![sym("and"), sym("word2"), 7], 2],
                                                                                        vec![sym("ret"), vec![sym("call"), "rt_acr_decode_local_down", sym("word2")]]
                                                                                    ],
                                                                                    vec![
                                                                                        sym("ret"),
                                                                                        vec![
                                                                                            sym("if"),
                                                                                            vec![sym("=="), sym("word2"), 6],
                                                                                            vec![sym("true")],
                                                                                            vec![sym("i64->val"), sym("word2")]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![sym("tailcall"), "rt_acr_recv_slow"]
                                                            ],
                                                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, sym("next")]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("mlk")], 0, 0]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("tailcall"), "rt_acr_recv_slow"]
        ],
        vec![
            sym("routine"),
            "rt_acr_recv_timeout",
            vec![vec![sym("ms"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("wm"), sym("i64"), vec![sym("val->i64"), sym("ms")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wm"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("st"), sym("val"), vec![sym("tc-load"), sym("root-stash")]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("st")], 7], 1],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("env"),
                                    sym("val"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("st")], 1]],
                                        8
                                    ]
                                ],
                                vec![
                                    sym("tl"),
                                    sym("val"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("st")], 1]],
                                        16
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("env")], 7], 1],
                                vec![sym("tailcall"), "rt_w2p_err_type_val"]
                            ],
                            vec![sym("tc-store"), sym("root-stash"), sym("tl")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("hd"),
                                        sym("val"),
                                        vec![
                                            sym("load"),
                                            sym("val"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("env")], 1]],
                                            8
                                        ]
                                    ],
                                    vec![
                                        sym("ok_s"),
                                        sym("val"),
                                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_ok"]]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("ok_s"), sym("hd")]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("m"), sym("i64"), vec![sym("sar"), sym("wm"), 3]],
                        vec![
                            sym("mc"),
                            sym("i64"),
                            vec![sym("if"), vec![sym(">"), sym("m"), 4611686018427], 4611686018427, sym("m")]
                        ],
                        vec![sym("dl"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("m"), 0],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122888]],
                                    0
                                ],
                                0
                            ],
                            vec![sym("set!"), sym("dl"), vec![sym("-"), -2, vec![sym("*"), sym("mc"), 1000000]]],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("mv0"), sym("val")], vec![sym("ok0"), sym("i64")]],
                                vec![sym("call"), "rt_acr_recv_mbox_impl", 0],
                                vec![sym("if"), vec![sym("!="), sym("ok0"), 0], vec![sym("tailcall"), "rt_acr_ok_cons", sym("mv0")]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("now"), 0],
                                        vec![
                                            sym("set!"),
                                            sym("dl"),
                                            vec![sym("call"), "rt_acr_dl_after", sym("now"), vec![sym("*"), sym("mc"), 1000000]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("mv"), sym("val")], vec![sym("ok"), sym("i64")]],
                        vec![sym("call"), "rt_acr_recv_mbox_impl", sym("dl")],
                        vec![sym("if"), vec![sym("=="), sym("ok"), 0], vec![sym("ret"), vec![None]]],
                        vec![sym("tailcall"), "rt_acr_ok_cons", sym("mv")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_ok_cons",
            vec![vec![sym("msg"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("msg_keep"), sym("val"), sym("msg")],
                    vec![
                        sym("ok_w"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sym_ok"]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ok_w"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("set!"),
                            sym("ok_w"),
                            vec![sym("val->i64"), vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_ok"]]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("ok_w"), 7], 3],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sym_ok"]],
                                0,
                                sym("ok_w")
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![sym("call"), "rt_b_cons", vec![sym("i64->val"), sym("ok_w")], sym("msg_keep")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_recv_mbox_raw",
            vec![vec![sym("dl"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("dl")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wd"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("mv"), sym("val")], vec![sym("ok"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_acr_recv_mbox_impl",
                        vec![sym("if"), vec![sym("<"), sym("wd"), 0], -1, vec![sym("sar"), sym("wd"), 3]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("ok"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("mv_keep"), sym("val"), sym("mv")],
                            vec![
                                sym("ok_s"),
                                sym("val"),
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_ok"]]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("ok_s"), sym("mv_keep")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_monitor",
            vec![vec![sym("pid"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pid")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 0],
                                248
                            ],
                            72
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_not_pid"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                            0
                        ],
                        0
                    ],
                    vec![sym("call-void"), "rt_w2p_enter_multicore"]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                        vec![
                            sym("self_act0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 122888]], 0]
                        ],
                        vec![
                            sym("self_act"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("self_act0"), 0],
                                sym("self_act0"),
                                vec![sym("call"), "rt_acr_current_actor"]
                            ]
                        ],
                        vec![
                            sym("raw_pid"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("pid")], 5]],
                                8
                            ]
                        ],
                        vec![sym("dst_node"), sym("i64"), vec![sym("shr"), sym("raw_pid"), 32]],
                        vec![sym("dst_local"), sym("i64"), vec![sym("and"), sym("raw_pid"), 4294967295]],
                        vec![
                            sym("my_node"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("dst_node"), sym("my_node")],
                            vec![sym("=="), sym("dst_node"), 0]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("cur_w"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 122896]], 0]
                                    ],
                                    vec![
                                        sym("cached"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("cur_w"), 0],
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 104],
                                            0
                                        ]
                                    ],
                                    vec![
                                        sym("cache_hit"),
                                        sym("b1"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("cached"), 0],
                                            vec![
                                                sym("=="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_w")], 112],
                                                sym("dst_local")
                                            ],
                                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cached")], 88], 0]
                                        ]
                                    ],
                                    vec![
                                        sym("target"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            sym("cache_hit"),
                                            sym("cached"),
                                            vec![sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("target"), 0],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("target"), 64]],
                                            vec![
                                                sym("wid"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("self_act")], 0]
                                            ],
                                            vec![sym("spill"), sym("i64"), 0]
                                        ],
                                        vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 88], 0],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 240], 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 240, sym("wid")],
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("not"), sym("cache_hit")],
                                                        vec![sym("call-void"), "rt_acr_desc_release", sym("target")]
                                                    ],
                                                    vec![sym("ret"), vec![sym("true")]]
                                                ],
                                                vec![sym("set!"), sym("spill"), 1]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("spill"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("mn"), sym("i64"), vec![sym("call"), "rt_w2p_mon_alloc"]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("mn"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("not"), sym("cache_hit")],
                                                            vec![sym("call-void"), "rt_acr_desc_release", sym("target")]
                                                        ],
                                                        vec![sym("call-void"), "rt_gc_oom"],
                                                        vec![sym("ret"), vec![None]]
                                                    ]
                                                ],
                                                vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 88], 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("mn")], 0, sym("wid")],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), sym("mn")],
                                                            8,
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 96]
                                                        ],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 96, sym("mn")],
                                                        vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("not"), sym("cache_hit")],
                                                            vec![sym("call-void"), "rt_acr_desc_release", sym("target")]
                                                        ],
                                                        vec![sym("ret"), vec![sym("true")]]
                                                    ]
                                                ],
                                                vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                                vec![sym("call-void"), "rt_w2p_mon_free", sym("mn")]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("not"), sym("cache_hit")],
                                            vec![sym("call-void"), "rt_acr_desc_release", sym("target")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("pid_keep"), sym("val"), sym("pid")],
                                    vec![
                                        sym("np"),
                                        sym("val"),
                                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_noproc"]]
                                    ],
                                    vec![
                                        sym("dn"),
                                        sym("val"),
                                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_down"]]
                                    ],
                                    vec![sym("tail1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("np"), vec![None]]],
                                    vec![sym("tail2"), sym("val"), vec![sym("call"), "rt_b_cons", sym("pid_keep"), sym("tail1")]],
                                    vec![sym("msg_val"), sym("val"), vec![sym("call"), "rt_b_cons", sym("dn"), sym("tail2")]],
                                    vec![sym("enc"), sym("i64"), vec![sym("call"), "rt_wire_encode", sym("msg_val"), 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), vec![sym("call"), "rt_acr_deliver_msg", sym("self_act"), sym("enc"), 0], 0],
                                    vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                ],
                                vec![sym("ret"), vec![sym("true")]]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("my_lid"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("self_act")], 0],
                                    4294967295
                                ]
                            ],
                            vec![
                                sym("ref"),
                                sym("i64"),
                                vec![
                                    sym("xadd"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rmon_next_ref"]],
                                    0,
                                    1
                                ]
                            ],
                            vec![sym("peer"), sym("i64"), vec![sym("call"), "rt_w2p_peer_lookup", sym("dst_node")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("peer"), 0],
                                vec![sym("<"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8], 0]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_deliver_rmon_down", sym("self_act"), sym("ref"), sym("raw_pid"), 3],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("ref"), 3]]]
                            ]
                        ],
                        vec![sym("call-void"), "rt_acr_reactor_ensure"],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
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
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("rc"), 0],
                                vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("rc"), 0],
                                vec![sym("call-void"), "rt_acr_deliver_rmon_down", sym("self_act"), sym("ref"), sym("raw_pid"), 3]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("ref"), 3]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_lib_shutdown",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_inited"]], 0],
                    0
                ],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_ctrl_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_inited"]], 0],
                    0
                ],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_node_listen_claimed"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("bk"), sym("i64"), vec![sym("sym-addr"), "rt_peer_buckets"]],
                    vec![sym("b"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("b"), 256],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("bk"), vec![sym("shl"), sym("b"), 3]]],
                                0
                            ],
                            0
                        ],
                        vec![sym("ret"), -1]
                    ],
                    vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), 1]]
                ]
            ],
            vec![sym("tailcall"), "rt_lib_shutdown"]
        ]
    ]
}

/// Return the complete list of trusted Alien-S v2 (data ...) and (routine ...) forms for the ACR runtime.
pub fn xa_acr_rt_forms() -> Val {
    xa_acr_rt_concat(vec![
        xa_acr_rt_data_forms(),
        xa_acr_links_data_forms(),
        xa_acr_rt_core_routines(),
        xa_acr_rt_sched_routines(),
        xa_acr_rt_abi_routines(),
        xa_acr_links_routines()
    ])
}

/// Return the exact signature allowlist matching every (routine ...) in xa-acr-rt-forms.
pub fn xa_acr_rt_expected_sigs() -> Val {
    xa_append_fast(
        vec![
            vec!["rt_acr_parse_env_u64", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_parse_sim_seed", None, vec!["i64"]],
            vec!["rt_acr_sim_rand", None, vec!["i64"]],
            vec!["rt_acr_scrub_qwords", vec!["i64", "i64"], None],
            vec!["rt_acr_scrub_tc", vec!["i64"], None],
            vec!["rt_acr_tc_ffi_release", vec!["i64"], None],
            vec!["rt_acr_slab_cold_push_locked", vec!["i64"], None],
            vec!["rt_acr_slab_cold_pop_locked", None, vec!["i64"]],
            vec!["rt_acr_alloc_actor_region", None, vec!["i64", "i64", "i64", "i64"]],
            vec!["rt_acr_free_actor_region", vec!["i64", "i64", "i64", "i64", "i64"], None],
            vec!["rt_acr_slab_warm_add_locked", vec!["i64"], None],
            vec!["rt_acr_slab_detach_excess", vec!["i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_slab_reclaim_yield", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_slab_reclaim_idle", vec!["i64", "i64", "i64"], None],
            vec!["rt_acr_tc_get", None, vec!["i64"]],
            vec!["rt_acr_tc_alloc", None, vec!["i64"]],
            vec!["rt_acr_madvise_pages", vec!["i64", "i64", "i64"], None],
            vec!["rt_acr_madvise_inward", vec!["i64", "i64"], None],
            vec!["rt_acr_tc_drop_cold_pages", vec!["i64"], None],
            vec!["rt_acr_tc_put", vec!["i64"], None],
            vec!["rt_acr_tc_fresh", None, vec!["i64"]],
            vec!["rt_acr_fn_needs_tc", vec!["val"], vec!["i64"]],
            vec!["rt_acr_tc_clean", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_tc_snapshot", vec!["i64", "i64", "i64"], None],
            vec!["rt_acr_cblk_alloc", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_cblk_shrink", vec!["i64", "i64"], None],
            vec!["rt_acr_cblk_free", vec!["i64"], None],
            vec!["rt_acr_nz_range", vec!["i64", "i64"], vec!["i64"]],
            vec!["rt_acr_snap_nnz", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_spk_pack", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_spk_unpack", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_snap_sparse", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_stk_detach", vec!["i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_snap_word", vec!["i64", "i64"], vec!["i64"]],
            vec!["rt_acr_stk_drop", vec!["i64"], None],
            vec!["rt_acr_stk_attach", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_glob_pop", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_sarg_try_inline", vec!["val"], vec!["i64", "i64", "i64"]],
            vec!["rt_acr_sarg_compact", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_sarg_free", vec!["i64"], None],
            vec!["rt_acr_mag_slot", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_mag_pop", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_mag_push", vec!["i64", "i64", "i64", "i64", "i64", "i64"], None],
            vec!["rt_acr_desc_alloc", None, vec!["i64"]],
            vec!["rt_acr_desc_recycle", vec!["i64"], None],
            vec!["rt_acr_tbl_ensure", None, vec!["i64"]],
            vec!["rt_acr_tbl_insert", vec!["i64"], None],
            vec!["rt_acr_tbl_lookup", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_tbl_unlink", vec!["i64"], None],
            vec!["rt_acr_theap_up", vec!["i64", "i64", "i64", "i64"], None],
            vec!["rt_acr_theap_down", vec!["i64", "i64", "i64", "i64"], None],
            vec!["rt_acr_theap_delete", vec!["i64", "i64"], None],
            vec!["rt_acr_timer_insert_locked", vec!["i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_timer_update_locked", vec!["i64", "i64", "i64"], None],
            vec!["rt_acr_timer_remove_locked", vec!["i64", "i64"], None],
            vec!["rt_acr_runq_push_locked", vec!["i64", "i64"], None],
            vec!["rt_acr_runq_dec_locked", vec!["i64", "i64"], None],
            vec!["rt_acr_pop_ready", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_wake_sleeping_peer", vec!["i64"], None],
            vec!["rt_acr_wake_sleeping_peer_io", vec!["i64"], None],
            vec!["rt_acr_signal_sleeping_peer", vec!["i64"], None],
            vec!["rt_acr_peer_runnext_locked", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_rn_tag", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_try_steal", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_no_thp_main", None, None],
            vec!["rt_acr_ensure_main", None, vec!["i64"]],
            vec!["rt_acr_current_actor", None, vec!["i64"]],
            vec!["rt_acr_claim_worker_wake_ex", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_claim_worker_wake", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_reactor_shard_has_waiters", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_reactor_kick_worker", vec!["i64"], None],
            vec!["rt_acr_signal_worker", vec!["i64", "i64"], None],
            vec!["rt_acr_wake_local_io", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_wake_batch_on_worker", vec!["i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_pool_pop", vec!["i64", "i64"], vec!["i64", "i64", "i64", "i64"]],
            vec!["rt_acr_init_tc", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_deliver_msg", vec!["i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_finish_handoff", None, None],
            vec!["rt_acr_try_recv_handoff", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_decode_local_down", vec!["i64"], vec!["val"]],
            vec!["rt_acr_deliver_local_down", vec!["i64", "i64", "i64", "i64"], None],
            vec!["rt_acr_reap_actor", vec!["i64", "i64", "i64"], None],
            vec!["rt_acr_slot_oom", vec!["i64", "i64"], None],
            vec!["rt_acr_worker_entry", vec!["i64"], None],
            vec!["rt_acr_sim_release", None, None],
            vec!["rt_acr_park_wait_io", vec!["i64"], None],
            vec!["rt_acr_wake_from_io", vec!["i64"], None],
            vec!["rt_acr_probe_fsgsbase", None, vec!["i64"]],
            vec!["rt_acr_probe_pagesz", None, vec!["i64"]],
            vec!["rt_acr_ensure_sched", None, None],
            vec!["rt_acr_reclaim_heap_keep_rb", vec!["i64"], None],
            vec!["rt_acr_actor_catch", vec!["val"], None],
            vec!["rt_acr_apply_list_entry", None, vec!["val"]],
            vec!["rt_acr_actor_entry", None, None],
            vec!["rt_acr_actor_finish", vec!["i64"], None],
            vec!["rt_acr_poll_slow", None, None],
            vec!["rt_acr_park_evac", None, None],
            vec!["rt_acr_park_restore", None, None],
            vec!["rt_acr_clock_now", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_dl_after", vec!["i64", "i64"], vec!["i64"]],
            vec!["rt_acr_park_timer_locked", vec!["i64", "i64", "i64"], vec!["i64"]],
            vec!["rt_acr_park_key", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_arm_pending_locked", vec!["i64", "i64", "i64", "i64"], vec!["i64", "i64"]],
            vec!["rt_acr_recv_mbox_impl", vec!["i64"], vec!["val", "i64"]],
            vec!["rt_acr_self", None, vec!["val"]],
            vec!["rt_acr_spawn", vec!["val", "val"], vec!["val"]],
            vec!["rt_acr_send", vec!["val", "val"], vec!["val"]],
            vec!["rt_acr_mv_detach", vec!["val"], vec!["i64"]],
            vec!["rt_acr_mv_drop", vec!["i64"], None],
            vec!["rt_acr_mv_pin_ok", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_mv_old_bump", vec!["i64"], vec!["i64"]],
            vec!["rt_acr_mv_adopt", vec!["i64"], vec!["val"]],
            vec!["rt_acr_send_move", vec!["val", "val"], vec!["val"]],
            vec!["rt_acr_recv_vec_kind", vec!["val", "i64"], vec!["val"]],
            vec!["rt_acr_recv_i64_vec", vec!["val"], vec!["val"]],
            vec!["rt_acr_recv_f64_vec", vec!["val"], vec!["val"]],
            vec!["rt_acr_recv_slow", None, vec!["val"]],
            vec!["rt_acr_recv", None, vec!["val"]],
            vec!["rt_acr_recv_timeout", vec!["val"], vec!["val"]],
            vec!["rt_acr_ok_cons", vec!["val"], vec!["val"]],
            vec!["rt_acr_recv_mbox_raw", vec!["val"], vec!["val"]],
            vec!["rt_acr_monitor", vec!["val"], vec!["val"]],
            vec!["rt_acr_lib_shutdown", None, vec!["i64"]]
        ],
        xa_acr_links_expected_sigs()
    )
}

/// Construct the checked 9-tuple runtime manifest for the ACR M:N green-actor runtime.
pub fn xa_acr_rt_manifest() -> Val {
    xa_acr_mk_manifest(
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
}

/// Extend fn-lbl-map with first-class ACR builtin closure mappings (__acr_b_*).
pub fn xa_acr_rt_bclo_fn_lbls(fn_lbl_map: Val) -> Val {
    let __th_1 = fn_lbl_map;
    let __th_2 = xa_sb_put("__acr_b_self", vec!["rt_acr_self", "rt_acr_clo_self", 0], __th_1);
    let __th_3 = xa_sb_put("__acr_b_spawn", vec!["rt_acr_spawn", "rt_acr_clo_spawn", 2], __th_2);
    let __th_4 = xa_sb_put("__acr_b_send", vec!["rt_acr_send", "rt_acr_clo_send", 2], __th_3);
    let __th_5 = xa_sb_put("__acr_b_recv", vec!["rt_acr_recv", "rt_acr_clo_recv", 0], __th_4);
    let __th_6 = xa_sb_put("__acr_b_recv_timeout", vec!["rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1], __th_5);
    let __th_7 = xa_sb_put(
        "__acr_b_recv_mbox_raw",
        vec!["rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1],
        __th_6
    );
    xa_sb_put("__acr_b_monitor", vec!["rt_acr_monitor", "rt_acr_clo_monitor", 1], __th_7)
}

/// Verify ACR runtime manifest validation, bclo map entries, live Alien-S v2 lowering,
/// handwritten ASM root signature checking, and stock privileged AIR verification.
pub fn xa_acr_selftest_runtime() -> Val {
    let man = xa_acr_rt_manifest();
    let vr = xa_acr_validate_manifest(man);
    if (!al_truthy(&(xa_acr_ok_p(vr)))) {
        panic!("{}", concat("acr-runtime-selftest: manifest validation failed: ", tail(vr)));
    } else {
        let vv = tail(vr);
        let opt_data = nth(0, vv);
        let opt_rforms = nth(1, vv);
        let opt_sigs = nth(2, vv);
        let bmap = xa_acr_rt_bclo_fn_lbls(HashMap::new());
        let b_self = xa_sb_get("__acr_b_self", bmap);
        let b_spawn = xa_sb_get("__acr_b_spawn", bmap);
        let b_mon = xa_sb_get("__acr_b_monitor", bmap);
        if (!((tail(b_self) == vec!["rt_acr_self", "rt_acr_clo_self", 0]) &&
            (tail(b_spawn) == vec!["rt_acr_spawn", "rt_acr_clo_spawn", 2]) &&
            (tail(b_mon) == vec!["rt_acr_monitor", "rt_acr_clo_monitor", 1]) &&
            xa_acr_rt_stock_asm_refs().is_none())) {
            panic!("{}", "acr-runtime-selftest: bclo-fn-lbls or stock-asm-refs mismatch");
        } else {
            let stock_raw = xa_air_rt_full_raw_and_lbl_map();
            let merged_sigs = {
                let __th_1 = xa_acr_merge_map(opt_sigs, nth(2, stock_raw));
                let __th_2 = xa_sb_put("rt_acr_reactor_ensure", None, __th_1);
                let __th_3 = xa_sb_put("rt_acr_reactor_poll_shard", None, __th_2);
                let __th_4 = xa_sb_put("rt_acr_reactor_steal_poll_peers", None, __th_3);
                let __th_5 = xa_sb_put("rt_acr_node_send_remote", vec!["val"], __th_4);
                let __th_6 = xa_sb_put("rt_acr_node_send_mon_req", vec!["i64"], __th_5);
                let __th_7 = xa_sb_put("rt_acr_node_send_down_async", None, __th_6);
                xa_sb_put("rt_acr_node_send_demon_async", None, __th_7)
            };
            let opt_fns0 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs);
            let opt_fns = xa_air_l_fix_effects_opts(opt_fns0, true);
            let asm_ok = xa_acr_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man));
            let opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, vec!["privileged"]);
            let ver = xa_air_verify_mod_opts(opt_lmod, true);
            if (nth(0, ver)).is_none() {
                panic!("{}", concat("acr-runtime-selftest: AIR verify failed: ", xa_be_x64_join_errs(nth(1, ver))));
            } else {
                concat("acr-runtime-selftest ok (", xa_list_len(opt_fns).to_string(), " routines, ", xa_list_len(xa_acr_man_asm_roots(man)).to_string(), " asm roots, ", xa_list_len(xa_acr_man_data_labels(man)).to_string(), " data labels, AIR verified)")
            }
        }
    }
}

