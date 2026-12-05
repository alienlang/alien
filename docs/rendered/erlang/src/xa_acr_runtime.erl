% [Alien pure view (erlang) | 27 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_rt_data_ir/0, xa_acr_rt_data_labels/0, xa_acr_rt_reloc_targets/0, xa_acr_x64_poll_ir/0, xa_acr_rt_asm_ir/0, xa_acr_rt_asm_ir_r15/0, xa_acr_rt_asm_roots/0, xa_acr_rt_stock_asm_refs/0, xa_acr_rt_forms/0, xa_acr_rt_expected_sigs/0, xa_acr_rt_manifest/0, xa_acr_rt_bclo_fn_lbls/1, xa_acr_selftest_runtime/0]).

%% Tail-recursively reverse-prepend elements of rxs onto acc.
% local
xa_acr_rt_rev_prepend(Rxs, Acc) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Acc;
        false -> xa_acr_rt_rev_prepend(al_cdr(Rxs), al_cons(al_car(Rxs), Acc))
    end.

%% Tail-recursively fold a list of form groups into a single reversed accumulator.
% local
xa_acr_rt_concat_rev(Groups, Acc) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> Acc;
        false -> xa_acr_rt_concat_rev(al_cdr(Groups), xa_acr_rt_rev_prepend(al_car(Groups), Acc))
    end.

%% Flatten a list of Alien-S v2 form groups preserving declaration order.
% local
xa_acr_rt_concat(Groups) ->
    lists:reverse(xa_acr_rt_concat_rev(Groups, nil)).

%% Emit forward normalized x86-64 .data IR for ACR scheduler globals, spinlocks,
%% configuration variables, and the 7 first-class ACR actor builtin closures.
xa_acr_rt_data_ir() ->
    lists:reverse(begin
    _Th1 = xa_asm(
        nil,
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
    ),
    _Th2 = xa_rt_data_bclo("acr_apply_list_clo", "rt_acr_apply_list_entry", 0, _Th1),
    _Th3 = xa_rt_data_bclo("rt_acr_clo_self", "rt_acr_self", 0, _Th2),
    _Th4 = xa_rt_data_bclo("rt_acr_clo_spawn", "rt_acr_spawn", 2, _Th3),
    _Th5 = xa_rt_data_bclo("rt_acr_clo_send", "rt_acr_send", 2, _Th4),
    _Th6 = xa_rt_data_bclo("rt_acr_clo_recv", "rt_acr_recv", 0, _Th5),
    _Th7 = xa_rt_data_bclo("rt_acr_clo_recv_timeout", "rt_acr_recv_timeout", 1, _Th6),
    _Th8 = xa_rt_data_bclo("rt_acr_clo_recv_mbox_raw", "rt_acr_recv_mbox_raw", 1, _Th7),
    xa_rt_data_bclo("rt_acr_clo_monitor", "rt_acr_monitor", 1, _Th8)
end).

%% Return the exact list of static .data labels defined by xa-acr-rt-data-ir.
xa_acr_rt_data_labels() ->
    [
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
    ].

%% Return the exact quad-label relocation targets referenced by xa-acr-rt-data-ir.
xa_acr_rt_reloc_targets() ->
    [
        "rt_acr_self",
        "rt_acr_spawn",
        "rt_acr_send",
        "rt_acr_recv",
        "rt_acr_recv_timeout",
        "rt_acr_recv_mbox_raw",
        "rt_acr_monitor",
        "rt_acr_apply_list_entry"
    ].

%% Subtract one reduction directly in GS-relative memory without clobbering a register.
% local
xa_acr_x64_decrement_reds(Acc) ->
    xa_op1(
        "ascii",
        bytes_concat([bytes_u32(746801253), bytes_byte(37), bytes_u32(122880), bytes_byte(1)]),
        Acc
    ).

%% Emit the three-instruction poll, preserving the signed <= 0 slow-path check.
xa_acr_x64_poll_ir() ->
    lists:reverse(xa_asm(
    nil,
    label("rt_acr_poll"),
    fun xa_acr_x64_decrement_reds/1,
    jcc("le", "rt_acr_poll_slow"),
    ret()
)).

%% Subtract one reduction from the r15-pinned TC (tc-r15 x86-64 Android) without touching %gs or a register.
% local
xa_acr_x64_decrement_reds_r15(Acc) ->
    xa_op1(
        "ascii",
        bytes_concat([bytes_byte(73), bytes_byte(131), bytes_byte(175), bytes_u32(122880), bytes_byte(1)]),
        Acc
    ).

%% Emit the tc-r15 poll fast path (x86-64 Android), with the same signed <= 0 slow-path check.
% local
xa_acr_x64_poll_ir_r15() ->
    lists:reverse(xa_asm(
    nil,
    label("rt_acr_poll"),
    fun xa_acr_x64_decrement_reds_r15/1,
    jcc("le", "rt_acr_poll_slow"),
    ret()
)).

%% Drop a lookup/owner reference; only the last reference takes the freelist lock.
% local
xa_acr_x64_desc_release_ir() ->
    lists:reverse(xa_asm(
    nil,
    label("rt_acr_desc_release"),
    mov_ri(0, -1),
    lock_xadd_mr(7, 208, 0),
    cmp_ri(0, 1),
    jcc("e", "rt_acr_desc_recycle"),
    ret()
)).

%% Raw Linux mremap (x86-64 syscall 25; the SysV 4th argument moves from rcx to r10) for the page-table moves of
%% linear packed-vector sends (rt_acr_mv_detach / rt_acr_mv_adopt), and madvise (28) for their copy fallback.
% local
xa_acr_x64_mremap_ir() ->
    lists:reverse(xa_asm(
    nil,
    label("rt_acr_sys_mremap"),
    mov_rr(10, 1),
    mov_ri(0, 25),
    syscall(),
    ret(),
    label("rt_acr_madvise"),
    mov_ri(0, 28),
    syscall(),
    ret()
)).

%% Prepend n qword stores of rax ([rdi+off], [rdi+off+8], ...) onto the reverse x86-64 IR accumulator acc.
% local
xa_acr_x64_zero_qwords(Off, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_acr_x64_zero_qwords(al_wrap((Off + 8)), al_wrap((N - 1)), xa_op3("mov-mr", 7, Off, 0, Acc))
    end.

%% Clear a retired descriptor (32 qwords) or the five control/root regions of an off-stack TC (as xa-acr-a64-clear-ir
%% does) with straight-line stores of a zeroed rax, clobbering only rax: short rep stosq runs pay microcode startup.
% local
xa_acr_x64_clear_ir() ->
    lists:reverse(xa_asm(
    nil,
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
)).

%% Combine the context switch, scheduler fast paths, and the off-stack reset helper.
xa_acr_rt_asm_ir() ->
    xa_acr_rt_concat(
        [
            xa_acr_x64_switch_ir(),
            xa_acr_x64_trampoline_ir(),
            xa_acr_x64_init_frame_ir(),
            xa_acr_x64_poll_ir(),
            xa_acr_x64_desc_release_ir(),
            xa_acr_x64_clear_ir(),
            xa_acr_x64_mremap_ir()
        ]
    ).

%% Combine the tc-r15 (x86-64 Android) context switch and poll with the shared x86-64 ACR stubs: zero %gs access,
%% FSGSBASE or arch_prctl.
xa_acr_rt_asm_ir_r15() ->
    xa_acr_rt_concat(
        [
            xa_acr_x64_switch_ir_r15(),
            xa_acr_x64_trampoline_ir(),
            xa_acr_x64_init_frame_ir(),
            xa_acr_x64_poll_ir_r15(),
            xa_acr_x64_desc_release_ir(),
            xa_acr_x64_clear_ir(),
            xa_acr_x64_mremap_ir()
        ]
    ).

%% Declare handwritten ASM root signatures checked by xa-acr-check-asm-calls.
xa_acr_rt_asm_roots() ->
    [
        ["rt_acr_ctx_switch", ["i64", "i64", "i64"], nil],
        ["rt_acr_ctx_init_frame", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_poll", nil, nil],
        ["rt_acr_desc_release", ["i64"], nil],
        ["rt_acr_clear_tc", ["i64"], nil],
        ["rt_acr_clear_desc", ["i64"], nil],
        ["rt_acr_sys_mremap", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_madvise", ["i64", "i64", "i64"], ["i64"]]
    ].

%% Return any stock runtime routines referenced directly from handwritten ASM IR.
xa_acr_rt_stock_asm_refs() ->
    nil.

%% Return static AIR (data ...) forms for ACR env keys, symbols, and diagnostics.
% local
xa_acr_rt_data_forms() ->
    [
        [data, "acr_d_env_workers", "raw", "ALIEN_ACR_WORKERS="],
        [data, "acr_d_env_budget", "raw", "ALIEN_ACR_BUDGET="],
        [data, "acr_d_env_stack_kb", "raw", "ALIEN_ACR_STACK_KB="],
        [data, "acr_d_env_max_live", "raw", "ALIEN_ACR_MAX_LIVE="],
        [data, "acr_d_env_max_mbox", "raw", "ALIEN_ACR_MAX_MBOX="],
        [data, "acr_d_env_fsgsbase", "raw", "ALIEN_ACR_FSGSBASE="],
        [data, "acr_d_env_pool_cap", "raw", "ALIEN_ACR_POOL_CAP="],
        [data, "acr_d_env_work_steal", "raw", "ALIEN_ACR_WORK_STEAL="],
        [data, "acr_d_env_slab", "raw", "ALIEN_ACR_SLAB="],
        [data, "acr_d_env_guard_pages", "raw", "ALIEN_ACR_GUARD_PAGES="],
        [data, "acr_d_env_nursery_kb", "raw", "ALIEN_ACR_NURSERY_KB="],
        [data, "acr_d_env_sim_seed", "raw", "ALIEN_ACR_SIM_SEED="],
        [data, "acr_d_env_sim_tc_oom", "raw", "ALIEN_ACR_SIM_TC_OOM="],
        [data, "acr_d_env_tc_cache", "raw", "ALIEN_ACR_TC_CACHE="],
        [data, "acr_d_auxv_path", "raw", "/proc/self/auxv"],
        [
            data,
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
            data,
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
        [data, "acr_d_sym_ok", "string", "ok"],
        [data, "acr_d_sym_err", "string", "err"],
        [data, "acr_d_sym_down", "string", "down"],
        [data, "acr_d_sym_normal", "string", "normal"],
        [data, "acr_d_sym_error", "string", "error"],
        [data, "acr_d_sym_noproc", "string", "noproc"],
        [data, "acr_d_msg_not_pid", "string", "Expected pid\n"],
        [data, "acr_d_msg_sched_err", "string", "ACR scheduler initialization error\n"],
        [data, "acr_d_msg_spawn_err", "string", "ACR actor spawn error\n"],
        [data, "acr_d_msg_max_live", "string", "ACR max live actors limit exceeded\n"],
        [data, "acr_d_msg_cap_err", "string", "ACR actor capture copy error\n"],
        [data, "acr_d_msg_net_err", "string", "Remote actor send is not supported in ACR mode\n"],
        [data, "acr_d_msg_not_actor", "string", "Actor operation called from non-actor native thread\n"],
        [data, "acr_d_msg_id_ovf", "string", "ACR local actor ID space exhausted\n"],
        [data, "acr_d_msg_mbox_full", "string", "ACR actor mailbox capacity exceeded\n"],
        [
            data,
            "acr_d_msg_mv_timeout",
            "string",
            "recv-i64-vec/recv-f64-vec: timed out waiting for a packed vector\n"
        ],
        [
            data,
            "acr_d_msg_mv_kind",
            "string",
            "recv-i64-vec/recv-f64-vec: message is not the expected packed vector\n"
        ],
        [
            data,
            "acr_d_msg_mv_remap",
            "string",
            "ACR linear send: heap pages could not be restored after a failed remap"
        ],
        [data, "acr_d_err_pfx", "string", "Error: "],
        [data, "acr_d_nl", "string", "\n"]
    ].

%% Return Alien-S v2 routines for env config parsing, the refcounted descriptor pool,
%% 65536-bucket actor hash table, runqueue helpers, and lazy main actor setup.
% local
xa_acr_rt_core_routines() ->
    [
        [
            routine,
            "rt_acr_parse_env_u64",
            [[key_ptr, i64], [key_len, i64], [def_val, i64], [min_val, i64], [max_val, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[vp, i64], [vl, i64]],
                [call, "rt_w2p_env_get", key_ptr, key_len],
                ['if', ['or', ['==', vp, 0], ['<=', vl, 0]], [ret, def_val]],
                [
                    'let',
                    [[acc, i64, 0], [i, i64, 0]],
                    [
                        while,
                        ['<', i, vl],
                        [
                            'let',
                            [[c, i64, [zext, i64, [load, i8, ['i64->ptr', vp], i]]]],
                            ['if', ['or', ['<', c, 48], ['>', c, 57]], [ret, def_val]],
                            [
                                'if',
                                ['>', acc, 900000000000000000],
                                ['set!', acc, max_val],
                                [
                                    progn,
                                    ['set!', acc, ['+', ['*', acc, 10], ['-', c, 48]]],
                                    ['if', ['>', acc, max_val], ['set!', acc, max_val]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    ['if', ['<', acc, min_val], [ret, min_val]],
                    ['if', ['>', acc, max_val], [ret, max_val]],
                    [ret, acc]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_parse_sim_seed",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[vp, i64], [vl, i64]],
                [call, "rt_w2p_env_get", ['val->i64', [data, "acr_d_env_sim_seed"]], 19],
                ['if', ['or', ['==', vp, 0], ['<=', vl, 0]], [ret, 0]],
                [
                    'let',
                    [[acc, i64, 0], [i, i64, 0]],
                    [
                        while,
                        ['<', i, vl],
                        [
                            'let*',
                            [[c, i64, [zext, i64, [load, i8, ['i64->ptr', vp], i]]], [digit, i64, ['-', c, 48]]],
                            ['if', ['or', ['<', c, 48], ['>', c, 57]], [ret, 0]],
                            ['if', ['u>', acc, [udiv, ['-', -1, digit], 10]], [ret, 0]],
                            ['set!', acc, ['+', ['*', acc, 10], digit]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, acc]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_sim_rand",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [rp, i64, ['sym-addr', "acr_sim_rng"]],
                    [x0, i64, [load, i64, ['i64->ptr', rp], 0]],
                    [x1, i64, ['xor', x0, [shr, x0, 12]]],
                    [x2, i64, ['xor', x1, [shl, x1, 25]]],
                    [x3, i64, ['xor', x2, [shr, x2, 27]]]
                ],
                [store, i64, ['i64->ptr', rp], 0, x3],
                [ret, ['*', x3, 2685821657736338717]]
            ]
        ],
        [
            routine,
            "rt_acr_scrub_qwords",
            [[p, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[i, i64, 0]],
                [
                    while,
                    ['<', i, n],
                    [
                        'if',
                        ['!=', [loadx, i64, ['i64->ptr', p], i, 8, 0], 0],
                        [storex, i64, ['i64->ptr', p], i, 8, 0, 0]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_scrub_tc",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_acr_scrub_qwords", tc, 64],
            ['call-void', "rt_acr_scrub_qwords", ['+', tc, 63392], 4],
            ['call-void', "rt_acr_scrub_qwords", ['+', tc, 65472], 8],
            ['call-void', "rt_acr_scrub_qwords", ['+', tc, 69632], 21],
            ['call-void', "rt_acr_scrub_qwords", ['+', tc, 122880], 16]
        ],
        [
            routine,
            "rt_acr_tc_ffi_release",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cur, i64, [load, i64, ['i64->ptr', ['+', tc, 70064]], 0]]],
                [
                    'if',
                    ['!=', cur, 0],
                    [
                        progn,
                        [store, i64, ['i64->ptr', ['+', tc, 70064]], 0, 0],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [sz, i64, [load, i64, ['i64->ptr', cur], 8]]],
                                ['if', ['!=', sz, 0], ['sys-void', munmap, cur, sz]],
                                ['set!', cur, nxt]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70080]], 0], 0],
                [store, i64, ['i64->ptr', ['+', tc, 70080]], 0, 0]
            ]
        ],
        [
            routine,
            "rt_acr_slab_cold_push_locked",
            [[stk, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[cp, i64, ['sym-addr', "acr_slab_cold_pages"]], [pg, i64, [load, i64, ['i64->ptr', cp], 0]]],
                [
                    'if',
                    ['or', ['==', pg, 0], ['>=', [load, i64, ['i64->ptr', pg], 8], 510]],
                    [
                        'let',
                        [[np, i64, [sys, mmap, 0, 4096, 3, 34, -1, 0]]],
                        ['if', ['or', ['<=', np, 0], ['u>', np, -4096]], [ret]],
                        [store, i64, ['i64->ptr', np], 0, pg],
                        [store, i64, ['i64->ptr', np], 8, 0],
                        [store, i64, ['i64->ptr', cp], 0, np],
                        ['set!', pg, np]
                    ]
                ],
                [
                    'let',
                    [[cnt, i64, [load, i64, ['i64->ptr', pg], 8]]],
                    [storex, i64, ['i64->ptr', pg], cnt, 8, 16, stk],
                    [store, i64, ['i64->ptr', pg], 8, ['+', cnt, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_slab_cold_pop_locked",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[cp, i64, ['sym-addr', "acr_slab_cold_pages"]], [pg, i64, [load, i64, ['i64->ptr', cp], 0]]],
                ['if', ['==', pg, 0], [ret, 0]],
                [
                    'let',
                    [[cnt, i64, [load, i64, ['i64->ptr', pg], 8]]],
                    [
                        'if',
                        ['<=', cnt, 0],
                        [
                            progn,
                            [store, i64, ['i64->ptr', cp], 0, [load, i64, ['i64->ptr', pg], 0]],
                            ['sys-void', munmap, pg, 4096],
                            [ret, 0]
                        ]
                    ],
                    [
                        'let*',
                        [[ni, i64, ['-', cnt, 1]], [stk, i64, [loadx, i64, ['i64->ptr', pg], ni, 8, 16]]],
                        [
                            'if',
                            ['==', ni, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', cp], 0, [load, i64, ['i64->ptr', pg], 0]],
                                ['sys-void', munmap, pg, 4096]
                            ],
                            [store, i64, ['i64->ptr', pg], 8, ni]
                        ],
                        [ret, stk]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_alloc_actor_region",
            nil,
            '->',
            [i64, i64, i64, i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [ssz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_stack_bytes"]], 0]],
                    [nsz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]],
                    [slab, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0]]
                ],
                [
                    'if',
                    ['==', slab, 0],
                    [
                        'let*',
                        [
                            [slot_sz, i64, ['+', ['+', ssz, ['if', ['==', ['arch-id'], 1], 147456, 135168]], nsz]],
                            [m, i64, [sys, mmap, 0, slot_sz, 3, 34, -1, 0]]
                        ],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0, 0, 0, 0]],
                        [
                            'if',
                            ['<', [sys, mprotect, m, ['if', ['==', ['arch-id'], 1], 16384, 4096], 0], 0],
                            [progn, ['sys-void', munmap, m, slot_sz], [ret, 0, 0, 0, 0]]
                        ],
                        ['let*', [[tc, i64, ['+', m, ssz]], [ns, i64, ['+', tc, 123008]]], [ret, m, tc, ns, ['+', ns, nsz]]]
                    ]
                ],
                [
                    'let*',
                    [
                        [slot_sz, i64, ['+', ['+', ssz, nsz], ['if', ['==', ['arch-id'], 1], 16384, 12288]]],
                        [lk, i64, ['sym-addr', "acr_slab_lock"]],
                        [fp, i64, ['sym-addr', "acr_slab_free"]],
                        [stk, i64, 0]
                    ],
                    [
                        'let',
                        [[mslot, i64, [call, "rt_acr_mag_slot", 124064]]],
                        [
                            'if',
                            ['!=', mslot, 0],
                            [
                                'let',
                                [[b, i64, [call, "rt_acr_mag_pop", mslot, 112, 120, lk, ['sym-addr', "acr_slab_batches"]]]],
                                [
                                    'if',
                                    ['!=', b, 0],
                                    ['let', [[ns, i64, ['+', b, 896]]], [ret, ['-', ['-', b, ssz], 2560], 0, ns, ['+', ns, nsz]]]
                                ]
                            ]
                        ]
                    ],
                    ['call-void', "rt_spin_lock", lk],
                    [
                        'let',
                        [[b, i64, [call, "rt_acr_glob_pop", fp, ['sym-addr', "acr_slab_batches"], 112, 120]]],
                        [
                            'if',
                            ['!=', b, 0],
                            [
                                progn,
                                ['call-void', "rt_acr_slab_warm_add_locked", -1],
                                ['call-void', "rt_spin_unlock", lk],
                                ['let', [[ns, i64, ['+', b, 896]]], [ret, ['-', ['-', b, ssz], 2560], 0, ns, ['+', ns, nsz]]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[cstk, i64, [call, "rt_acr_slab_cold_pop_locked"]]],
                        [
                            'if',
                            ['!=', cstk, 0],
                            [
                                progn,
                                ['call-void', "rt_spin_unlock", lk],
                                ['let', [[ns, i64, ['+', ['+', cstk, ssz], 3456]]], [ret, cstk, 0, ns, ['+', ns, nsz]]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [
                            [cur, i64, [load, i64, ['i64->ptr', ['sym-addr', "acr_slab_cur"]], 0]],
                            ['end', i64, [load, i64, ['i64->ptr', ['sym-addr', "acr_slab_end"]], 0]]
                        ],
                        [
                            'if',
                            ['or', ['==', cur, 0], ['u>', ['+', cur, slot_sz], 'end']],
                            [
                                'let*',
                                [[chunk_sz, i64, ['*', slot_sz, 256]], [m, i64, [sys, mmap, 0, chunk_sz, 3, 34, -1, 0]]],
                                [
                                    'if',
                                    ['or', ['<=', m, 0], ['u>', m, -4096]],
                                    [progn, ['call-void', "rt_spin_unlock", lk], [ret, 0, 0, 0, 0]]
                                ],
                                ['set!', cur, m],
                                ['set!', 'end', ['+', m, chunk_sz]],
                                [store, i64, ['i64->ptr', ['sym-addr', "acr_slab_end"]], 0, 'end']
                            ]
                        ],
                        ['set!', stk, cur],
                        [store, i64, ['i64->ptr', ['sym-addr', "acr_slab_cur"]], 0, ['+', cur, slot_sz]]
                    ],
                    ['call-void', "rt_spin_unlock", lk],
                    ['let', [[ns, i64, ['+', ['+', stk, ssz], 3456]]], [ret, stk, 0, ns, ['+', ns, nsz]]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_free_actor_region",
            [[stk, i64], [tc, i64], [ns, i64], [rb, i64], [ssz, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['or', ['==', stk, 0], ['<=', ssz, 0]], [ret]],
            [
                'let*',
                [
                    [nsz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]],
                    [slab, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0]],
                    [b, i64, ['+', ['+', stk, ssz], 2560]],
                    [cns, i64, ['if', ['==', slab, 0], ['+', tc, 123008], ['+', b, 896]]]
                ],
                ['if', ['and', ['!=', ns, 0], ['!=', ns, cns]], ['sys-void', munmap, ns, nsz]],
                ['if', ['and', ['!=', rb, 0], ['!=', rb, ['+', cns, nsz]]], ['sys-void', munmap, rb, 4096]],
                [
                    'if',
                    ['!=', slab, 0],
                    [
                        'let',
                        [
                            [lk, i64, ['sym-addr', "acr_slab_lock"]],
                            [fp, i64, ['sym-addr', "acr_slab_free"]],
                            [mslot, i64, [call, "rt_acr_mag_slot", 124064]]
                        ],
                        [
                            'if',
                            ['!=', mslot, 0],
                            [
                                progn,
                                ['call-void', "rt_acr_mag_push", mslot, b, 112, 120, lk, ['sym-addr', "acr_slab_batches"]],
                                [ret]
                            ]
                        ],
                        ['call-void', "rt_spin_lock", lk],
                        [store, i64, ['i64->ptr', b], 112, [load, i64, ['i64->ptr', fp], 0]],
                        [store, i64, ['i64->ptr', fp], 0, b],
                        ['call-void', "rt_acr_slab_warm_add_locked", 1],
                        ['call-void', "rt_spin_unlock", lk],
                        [ret]
                    ]
                ],
                [
                    'if',
                    ['==', tc, ['+', stk, ssz]],
                    ['sys-void', munmap, stk, ['+', ['+', ssz, ['if', ['==', ['arch-id'], 1], 147456, 135168]], nsz]],
                    [progn, ['sys-void', munmap, tc, 131072], ['sys-void', munmap, stk, ssz]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_slab_warm_add_locked",
            [[delta, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[p, ptr, ['i64->ptr', ['sym-addr', "acr_slab_warm_count"]]]],
                ['store-rel', i64, p, 0, ['+', [load, i64, p, 0], delta]]
            ]
        ],
        [
            routine,
            "rt_acr_slab_detach_excess",
            [[gb, i64], [fp, i64], [keep, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[bp, i64, gb], [sp, i64, fp], [room, i64, keep]],
                [
                    while,
                    ['>=', room, 32],
                    [
                        'let',
                        [[b, i64, [load, i64, ['i64->ptr', bp], 0]]],
                        ['if', ['==', b, 0], [break]],
                        ['set!', bp, ['+', b, 120]],
                        ['set!', room, ['-', room, 32]]
                    ]
                ],
                [
                    'let',
                    [[b, i64, [load, i64, ['i64->ptr', bp], 0]]],
                    [
                        'if',
                        ['!=', b, 0],
                        [
                            progn,
                            [store, i64, ['i64->ptr', bp], 0, [load, i64, ['i64->ptr', b], 120]],
                            ['call-void', "rt_acr_slab_warm_add_locked", -32],
                            [ret, b]
                        ]
                    ]
                ],
                [
                    while,
                    ['>', room, 0],
                    [
                        'let',
                        [[s, i64, [load, i64, ['i64->ptr', sp], 0]]],
                        ['if', ['==', s, 0], [ret, 0]],
                        ['set!', sp, ['+', s, 112]],
                        ['set!', room, ['-', room, 1]]
                    ]
                ],
                [
                    'let',
                    [[s, i64, [load, i64, ['i64->ptr', sp], 0]]],
                    [
                        'if',
                        ['!=', s, 0],
                        [
                            'let',
                            [[last, i64, s], [k, i64, 1]],
                            [
                                while,
                                ['and', ['<', k, 32], ['!=', [load, i64, ['i64->ptr', last], 112], 0]],
                                ['set!', last, [load, i64, ['i64->ptr', last], 112]],
                                ['set!', k, ['+', k, 1]]
                            ],
                            [store, i64, ['i64->ptr', sp], 0, [load, i64, ['i64->ptr', last], 112]],
                            [store, i64, ['i64->ptr', last], 112, 0],
                            ['call-void', "rt_acr_slab_warm_add_locked", ['-', 0, k]]
                        ]
                    ],
                    [ret, s]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_slab_reclaim_yield",
            [[w, i64], [wseq_s, i64], [dl, i64], [epfd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', w], 32], wseq_s], [ret, 1]],
            [
                'if',
                ['>', dl, 0],
                [
                    'let',
                    [[now, i64, [call, "rt_w1s_now_ns"]]],
                    ['if', ['or', ['<', now, 0], ['>=', now, dl]], [ret, 1]]
                ]
            ],
            ['if', ['>=', epfd, 0], ['if', ['>', [call, "rt_w1s_ppoll_fd", epfd, 1, 0], 0], [ret, 1]]],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_slab_reclaim_idle",
            [[w, i64], [wseq_s, i64], [dl, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0], 0], [ret]],
            [
                'let*',
                [
                    [ssz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_stack_bytes"]], 0]],
                    [nsz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]],
                    [slot_sz, i64, ['+', ['+', ssz, nsz], ['if', ['==', ['arch-id'], 1], 16384, 12288]]],
                    [pcap, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_pool_cap"]], 0]],
                    [keep, i64, ['if', ['<=', pcap, 16], 0, 64]],
                    [warm, i64, ['sym-addr', "acr_slab_warm_count"]],
                    [lk, i64, ['sym-addr', "acr_slab_lock"]],
                    [gb, i64, ['sym-addr', "acr_slab_batches"]],
                    [fp, i64, ['sym-addr', "acr_slab_free"]],
                    [sp_buf, i64, ['ptr->i64', [alloca, 256]]],
                    [shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]],
                    [wid, i64, [load, i64, ['i64->ptr', w], 72]],
                    [
                        sh,
                        i64,
                        [
                            'if',
                            [
                                'and',
                                ['!=', shs, 0],
                                ['>=', wid, 0],
                                ['<', wid, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]
                            ],
                            ['+', shs, [shl, wid, 7]],
                            0
                        ]
                    ],
                    [
                        epfd,
                        i64,
                        [
                            'if',
                            ['and', ['!=', sh, 0], ['>', ['load-acq', i64, ['i64->ptr', sh], 32], 0]],
                            [load, i64, ['i64->ptr', sh], 8],
                            -1
                        ]
                    ]
                ],
                [
                    'if',
                    ['<=', pcap, 16],
                    [
                        'let',
                        [[mslot, i64, ['+', [load, i64, ['i64->ptr', w], 48], 124064]]],
                        [
                            while,
                            [
                                'and',
                                ['>', [load, i64, ['i64->ptr', mslot], 8], pcap],
                                ['==', [call, "rt_acr_slab_reclaim_yield", w, wseq_s, dl, epfd], 0]
                            ],
                            [
                                'let*',
                                [
                                    [b, i64, [load, i64, ['i64->ptr', mslot], 0]],
                                    [nxt, i64, [load, i64, ['i64->ptr', b], 112]],
                                    [s0, i64, ['-', ['-', b, ssz], 2560]]
                                ],
                                [store, i64, ['i64->ptr', mslot], 0, nxt],
                                [store, i64, ['i64->ptr', mslot], 8, ['-', [load, i64, ['i64->ptr', mslot], 8], 1]],
                                ['call-void', "rt_acr_madvise_inward", s0, ['+', s0, slot_sz]],
                                ['call-void', "rt_spin_lock", lk],
                                ['call-void', "rt_acr_slab_cold_push_locked", s0],
                                ['call-void', "rt_spin_unlock", lk]
                            ]
                        ]
                    ]
                ],
                [
                    while,
                    [
                        'and',
                        ['>', ['load-acq', i64, ['i64->ptr', warm], 0], keep],
                        ['==', [call, "rt_acr_slab_reclaim_yield", w, wseq_s, dl, epfd], 0]
                    ],
                    [
                        'let',
                        [[batch, i64, 0], [cnt, i64, 0]],
                        ['call-void', "rt_spin_lock", lk],
                        [
                            'if',
                            [
                                'and',
                                ['==', ['load-acq', i64, ['i64->ptr', w], 32], wseq_s],
                                ['>', [load, i64, ['i64->ptr', warm], 0], keep]
                            ],
                            ['set!', batch, [call, "rt_acr_slab_detach_excess", gb, fp, keep]]
                        ],
                        ['call-void', "rt_spin_unlock", lk],
                        ['if', ['==', batch, 0], [break]],
                        [
                            'let',
                            [[cur, i64, batch]],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [[nxt, i64, [load, i64, ['i64->ptr', cur], 112]], [s0, i64, ['-', ['-', cur, ssz], 2560]]],
                                    ['call-void', "rt_acr_madvise_inward", s0, ['+', s0, slot_sz]],
                                    [
                                        'if',
                                        ['<', cnt, 32],
                                        [progn, [storex, i64, ['i64->ptr', sp_buf], cnt, 8, 0, s0], ['set!', cnt, ['+', cnt, 1]]],
                                        [
                                            progn,
                                            ['call-void', "rt_spin_lock", lk],
                                            ['call-void', "rt_acr_slab_cold_push_locked", s0],
                                            ['call-void', "rt_spin_unlock", lk]
                                        ]
                                    ],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['>', cnt, 0],
                            [
                                progn,
                                ['call-void', "rt_spin_lock", lk],
                                [
                                    'let',
                                    [[j, i64, 0]],
                                    [
                                        while,
                                        ['<', j, cnt],
                                        ['call-void', "rt_acr_slab_cold_push_locked", [loadx, i64, ['i64->ptr', sp_buf], j, 8, 0]],
                                        ['set!', j, ['+', j, 1]]
                                    ]
                                ],
                                ['call-void', "rt_spin_unlock", lk]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [
                        [tlk, i64, ['sym-addr', "acr_tcp_lock"]],
                        [tgb, i64, ['sym-addr', "acr_tcp_batches"]],
                        [keep_b, i64, ['if', ['<=', pcap, 16], 0, 2]]
                    ],
                    [
                        while,
                        [
                            'and',
                            ['!=', ['load-acq', i64, ['i64->ptr', tgb], 0], 0],
                            ['==', [call, "rt_acr_slab_reclaim_yield", w, wseq_s, dl, epfd], 0]
                        ],
                        [
                            'let',
                            [[tb, i64, 0]],
                            ['call-void', "rt_spin_lock", tlk],
                            [
                                'if',
                                ['==', ['load-acq', i64, ['i64->ptr', w], 32], wseq_s],
                                [
                                    'let',
                                    [[prev, i64, 0], [cur, i64, [load, i64, ['i64->ptr', tgb], 0]], [seen, i64, 0]],
                                    [
                                        while,
                                        ['and', ['!=', cur, 0], ['<', seen, keep_b]],
                                        ['set!', prev, cur],
                                        ['set!', cur, [load, i64, ['i64->ptr', ['+', cur, 122952]], 0]],
                                        ['set!', seen, ['+', seen, 1]]
                                    ],
                                    [
                                        'if',
                                        ['and', ['!=', cur, 0], ['==', [load, i64, ['i64->ptr', ['+', cur, 122992]], 0], 0]],
                                        [
                                            'let',
                                            [[nxt, i64, [load, i64, ['i64->ptr', ['+', cur, 122952]], 0]]],
                                            [
                                                'if',
                                                ['==', prev, 0],
                                                [store, i64, ['i64->ptr', tgb], 0, nxt],
                                                [store, i64, ['i64->ptr', ['+', prev, 122952]], 0, nxt]
                                            ],
                                            [store, i64, ['i64->ptr', ['+', cur, 122952]], 0, 0],
                                            ['set!', tb, cur]
                                        ]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_spin_unlock", tlk],
                            ['if', ['==', tb, 0], [break]],
                            [
                                'let',
                                [[c, i64, tb]],
                                [
                                    while,
                                    ['!=', c, 0],
                                    [
                                        'let',
                                        [[nx, i64, [load, i64, ['i64->ptr', ['+', c, 122944]], 0]]],
                                        ['call-void', "rt_acr_tc_drop_cold_pages", c],
                                        ['set!', c, nx]
                                    ]
                                ]
                            ],
                            [store, i64, ['i64->ptr', ['+', tb, 122992]], 0, 1],
                            ['call-void', "rt_spin_lock", tlk],
                            [
                                'let',
                                [[tail, i64, [load, i64, ['i64->ptr', tgb], 0]]],
                                [
                                    'if',
                                    ['==', tail, 0],
                                    [store, i64, ['i64->ptr', tgb], 0, tb],
                                    [
                                        progn,
                                        [
                                            while,
                                            ['!=', [load, i64, ['i64->ptr', ['+', tail, 122952]], 0], 0],
                                            ['set!', tail, [load, i64, ['i64->ptr', ['+', tail, 122952]], 0]]
                                        ],
                                        [store, i64, ['i64->ptr', ['+', tail, 122952]], 0, tb]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_spin_unlock", tlk]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_glob_pop",
            [[fp, i64], [gbatch, i64], [link, i64], [blink, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[h, i64, [load, i64, ['i64->ptr', fp], 0]]],
                [
                    'if',
                    ['!=', h, 0],
                    [progn, [store, i64, ['i64->ptr', fp], 0, [load, i64, ['i64->ptr', ['+', h, link]], 0]], [ret, h]]
                ]
            ],
            [
                'let',
                [[b, i64, [load, i64, ['i64->ptr', gbatch], 0]]],
                ['if', ['==', b, 0], [ret, 0]],
                [store, i64, ['i64->ptr', gbatch], 0, [load, i64, ['i64->ptr', ['+', b, blink]], 0]],
                [store, i64, ['i64->ptr', fp], 0, [load, i64, ['i64->ptr', ['+', b, link]], 0]],
                [ret, b]
            ]
        ],
        [
            routine,
            "rt_acr_tc_get",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_tcp_lock"]],
                    [fp, i64, ['sym-addr', "acr_tcp_free"]],
                    [batches, i64, ['sym-addr', "acr_tcp_batches"]],
                    [mslot, i64, [call, "rt_acr_mag_slot", 124088]]
                ],
                [
                    'if',
                    ['!=', mslot, 0],
                    [
                        'let',
                        [[tc, i64, [call, "rt_acr_mag_pop", mslot, 122944, 122952, lk, batches]]],
                        ['if', ['!=', tc, 0], [ret, tc]]
                    ]
                ],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[tc, i64, [call, "rt_acr_glob_pop", fp, batches, 122944, 122952]]],
                    ['if', ['!=', tc, 0], [progn, ['call-void', "rt_spin_unlock", lk], [ret, tc]]]
                ],
                [
                    'let',
                    [
                        [cur, i64, [load, i64, ['i64->ptr', ['sym-addr', "acr_tcp_cur"]], 0]],
                        ['end', i64, [load, i64, ['i64->ptr', ['sym-addr', "acr_tcp_end"]], 0]]
                    ],
                    [
                        'if',
                        ['==', cur, 'end'],
                        [
                            'let',
                            [[m, i64, [sys, mmap, 0, 4325376, 3, 34, -1, 0]]],
                            [
                                'if',
                                ['or', ['<=', m, 0], ['u>', m, -4096]],
                                [progn, ['call-void', "rt_spin_unlock", lk], [ret, 0]]
                            ],
                            ['set!', cur, m],
                            [store, i64, ['i64->ptr', ['sym-addr', "acr_tcp_end"]], 0, ['+', m, 4325376]]
                        ]
                    ],
                    [store, i64, ['i64->ptr', ['sym-addr', "acr_tcp_cur"]], 0, ['+', cur, 135168]],
                    ['call-void', "rt_spin_unlock", lk],
                    [ret, cur]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_madvise_pages",
            [[lo, i64], [hi, i64], [pg, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[a, i64, ['and', ['+', lo, ['-', pg, 1]], ['-', 0, pg]]], [b, i64, ['and', hi, ['-', 0, pg]]]],
                ['if', ['u<', a, b], [call, "rt_acr_madvise", a, ['-', b, a], 4]],
                [ret]
            ]
        ],
        [
            routine,
            "rt_acr_madvise_inward",
            [[lo, i64], [hi, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[pg, i64, 0]],
                [
                    impl,
                    [apple, ['set!', pg, 16384]],
                    [
                        portable,
                        [
                            progn,
                            ['set!', pg, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tc_pgsz"]], 0]],
                            [
                                'if',
                                ['==', pg, 0],
                                [
                                    progn,
                                    ['set!', pg, [call, "rt_acr_probe_pagesz"]],
                                    ['if', ['!=', pg, 0], ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_tc_pgsz"]], 0, pg]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_acr_madvise_pages", lo, hi, pg],
                [ret]
            ]
        ],
        [
            routine,
            "rt_acr_tc_drop_cold_pages",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [pg, i64, 0],
                    [
                        room,
                        i64,
                        [
                            'if',
                            [
                                'u<',
                                [load, i64, ['i64->ptr', ['+', tc, 69936]], 0],
                                [load, i64, ['i64->ptr', ['+', tc, 69944]], 0]
                            ],
                            1,
                            0
                        ]
                    ]
                ],
                [
                    impl,
                    [apple, ['set!', pg, 16384]],
                    [portable, ['set!', pg, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tc_pgsz"]], 0]]]
                ],
                ['if', ['==', pg, 0], [ret]],
                [
                    'if',
                    ['!=', room, 0],
                    [
                        progn,
                        ['call-void', "rt_acr_madvise_pages", tc, ['+', tc, 69632], pg],
                        ['call-void', "rt_acr_madvise_pages", ['+', tc, 73728], ['+', tc, 122880], pg]
                    ],
                    ['call-void', "rt_acr_madvise_pages", tc, ['+', tc, 122880], pg]
                ],
                [ret]
            ]
        ],
        [
            routine,
            "rt_acr_tc_put",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_tcp_lock"]],
                    [fp, i64, ['sym-addr', "acr_tcp_free"]],
                    [mslot, i64, [call, "rt_acr_mag_slot", 124088]]
                ],
                [
                    'if',
                    ['and', ['!=', mslot, 0], ['>=', [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_cache"]], 0], 64]],
                    [
                        'let*',
                        [[dp, ptr, ['i64->ptr', ['+', mslot, 24]]], [d, i64, ['-', [load, i64, dp, 0], 1]]],
                        [
                            'if',
                            ['<=', d, -16],
                            [progn, [store, i64, dp, 0, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0, d]],
                            [store, i64, dp, 0, d]
                        ]
                    ],
                    [xadd, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0, -1]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 122992]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 123000]], 0, 0],
                [
                    'if',
                    ['<=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_pool_cap"]], 0], 16],
                    ['call-void', "rt_acr_tc_drop_cold_pages", tc]
                ],
                [
                    'if',
                    ['!=', mslot, 0],
                    [
                        progn,
                        ['call-void', "rt_acr_mag_push", mslot, tc, 122944, 122952, lk, ['sym-addr', "acr_tcp_batches"]],
                        [ret]
                    ]
                ],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', ['+', tc, 122944]], 0, [load, i64, ['i64->ptr', fp], 0]],
                [store, i64, ['i64->ptr', fp], 0, tc],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ],
        [
            routine,
            "rt_acr_tc_fresh",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tc, i64, [call, "rt_acr_tc_alloc"]]],
                ['if', ['==', tc, 0], [ret, 0]],
                ['call-void', "rt_acr_clear_tc", tc],
                [store, i64, ['i64->ptr', tc], 0, tc],
                [store, val, ['i64->ptr', tc], 65480, [nil]],
                [ret, tc]
            ]
        ],
        [
            routine,
            "rt_acr_tc_alloc",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tc, i64, [call, "rt_acr_tc_get"]]],
                [
                    'if',
                    ['!=', tc, 0],
                    [
                        'let',
                        [[mslot, i64, [call, "rt_acr_mag_slot", 124088]]],
                        [
                            'if',
                            ['and', ['!=', mslot, 0], ['>=', [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_cache"]], 0], 64]],
                            [
                                'let*',
                                [[dp, ptr, ['i64->ptr', ['+', mslot, 24]]], [d, i64, ['+', [load, i64, dp, 0], 1]]],
                                [
                                    'if',
                                    ['>=', d, 16],
                                    [progn, [store, i64, dp, 0, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0, d]],
                                    [store, i64, dp, 0, d]
                                ]
                            ],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0, 1]
                        ]
                    ]
                ],
                [ret, tc]
            ]
        ],
        [
            routine,
            "rt_acr_fn_needs_tc",
            [[fn, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [obj, i64, ['-', ['val->i64', fn], 4]],
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [hp, i64, ['hp-get']],
                    [os, i64, ['tc-load', 'old-start']],
                    [ob, i64, ['tc-load', 'old-bump']]
                ],
                [
                    ret,
                    [
                        'if',
                        [
                            'or',
                            ['and', ['!=', ns, 0], ['u>=', obj, ns], ['u<', obj, hp]],
                            ['and', ['!=', os, 0], ['u>=', obj, os], ['u<', obj, ob]]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tc_clean",
            [[tc, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tp, ptr, ['i64->ptr', tc]]],
                [
                    ret,
                    [
                        'if',
                        [
                            'or',
                            ['!=', [load, i64, tp, 208], 0],
                            ['!=', [load, i64, tp, 200], 0],
                            ['!=', [load, i64, tp, 320], 0],
                            ['!=', [load, i64, tp, 400], 0],
                            ['!=', [load, i64, tp, 65472], 0],
                            ['!=', [load, i64, tp, 65496], 0],
                            ['!=', [load, i64, tp, 69632], 0],
                            ['!=', [load, i64, tp, 70040], 0],
                            ['!=', [load, i64, tp, 70056], 0],
                            ['!=', [load, i64, tp, 70064], 0],
                            ['!=', [load, i64, tp, 122904], 0],
                            ['!=', [load, i64, tp, 122984], 0]
                        ],
                        0,
                        1
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tc_snapshot",
            [[tc, i64], [b, i64], [restore, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['==', restore, 0],
                [
                    progn,
                    [memcpy, ['i64->ptr', b], ['i64->ptr', ['+', tc, 122880]], 112],
                    [memcpy, ['i64->ptr', ['+', b, 112]], ['i64->ptr', ['+', tc, 8]], 504],
                    [memcpy, ['i64->ptr', ['+', b, 616]], ['i64->ptr', ['+', tc, 63392]], 32],
                    [memcpy, ['i64->ptr', ['+', b, 648]], ['i64->ptr', ['+', tc, 65472]], 64],
                    [memcpy, ['i64->ptr', ['+', b, 712]], ['i64->ptr', ['+', tc, 69632]], 168]
                ],
                [
                    progn,
                    [memcpy, ['i64->ptr', ['+', tc, 122880]], ['i64->ptr', b], 112],
                    [memcpy, ['i64->ptr', ['+', tc, 8]], ['i64->ptr', ['+', b, 112]], 504],
                    [memcpy, ['i64->ptr', ['+', tc, 63392]], ['i64->ptr', ['+', b, 616]], 32],
                    [memcpy, ['i64->ptr', ['+', tc, 65472]], ['i64->ptr', ['+', b, 648]], 64],
                    [memcpy, ['i64->ptr', ['+', tc, 69632]], ['i64->ptr', ['+', b, 712]], 168],
                    [store, i64, ['i64->ptr', tc], 0, tc]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_cblk_alloc",
            [[cls, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_cblk_lock"]],
                    [fp, i64, ['+', ['sym-addr', "acr_cblk_free"], [shl, cls, 3]]],
                    [gb, i64, ['+', ['sym-addr', "acr_cblk_batches"], [shl, cls, 3]]],
                    [bsz, i64, [shl, ['+', cls, 1], 6]],
                    [mslot, i64, [call, "rt_acr_mag_slot", ['+', 124128, [shl, cls, 4]]]]
                ],
                [
                    'if',
                    ['!=', mslot, 0],
                    [
                        'let',
                        [[mb, i64, [call, "rt_acr_mag_pop", mslot, 0, 8, lk, gb]]],
                        ['if', ['!=', mb, 0], [ret, mb]],
                        [
                            'let*',
                            [[bp, i64, [call, "rt_acr_mag_slot", 124640]], [p, i64, [load, i64, ['i64->ptr', bp], 0]]],
                            [
                                'if',
                                ['or', ['==', p, 0], ['u>', ['+', p, bsz], [load, i64, ['i64->ptr', bp], 8]]],
                                [
                                    'let',
                                    [[m, i64, [sys, mmap, 0, 262144, 3, 32802, -1, 0]]],
                                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                                    ['set!', p, m],
                                    [store, i64, ['i64->ptr', bp], 8, ['+', m, 262144]]
                                ]
                            ],
                            [store, i64, ['i64->ptr', bp], 0, ['+', p, bsz]],
                            [ret, p]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[gbk, i64, [call, "rt_acr_glob_pop", fp, gb, 0, 8]]],
                    ['if', ['!=', gbk, 0], [progn, ['call-void', "rt_spin_unlock", lk], [ret, gbk]]]
                ],
                [
                    'let',
                    [
                        [p, i64, [load, i64, ['i64->ptr', ['sym-addr', "acr_cblk_ptr"]], 0]],
                        [e, i64, [load, i64, ['i64->ptr', ['sym-addr', "acr_cblk_end"]], 0]]
                    ],
                    [
                        'if',
                        ['or', ['==', p, 0], ['u>', ['+', p, bsz], e]],
                        [
                            'let',
                            [[m, i64, [sys, mmap, 0, 1048576, 3, 34, -1, 0]]],
                            [
                                'if',
                                ['or', ['<=', m, 0], ['u>', m, -4096]],
                                [progn, ['call-void', "rt_spin_unlock", lk], [ret, 0]]
                            ],
                            ['set!', p, m],
                            [store, i64, ['i64->ptr', ['sym-addr', "acr_cblk_end"]], 0, ['+', m, 1048576]]
                        ]
                    ],
                    [store, i64, ['i64->ptr', ['sym-addr', "acr_cblk_ptr"]], 0, ['+', p, bsz]],
                    ['call-void', "rt_spin_unlock", lk],
                    [ret, p]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_cblk_shrink",
            [[b, i64], [ncls, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cls, i64, [load, i64, ['i64->ptr', b], 0]], [bp, i64, [call, "rt_acr_mag_slot", 124640]]],
                ['if', ['or', ['==', bp, 0], ['>=', ncls, cls]], [ret]],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', bp], 0], ['+', b, [shl, ['+', cls, 1], 6]]],
                    [
                        progn,
                        [store, i64, ['i64->ptr', bp], 0, ['+', b, [shl, ['+', ncls, 1], 6]]],
                        [store, i64, ['i64->ptr', b], 0, ncls]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_cblk_free",
            [[b, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [cls, i64, [load, i64, ['i64->ptr', b], 0]],
                    [lk, i64, ['sym-addr', "acr_cblk_lock"]],
                    [fp, i64, ['+', ['sym-addr', "acr_cblk_free"], [shl, cls, 3]]],
                    [mslot, i64, [call, "rt_acr_mag_slot", ['+', 124128, [shl, cls, 4]]]]
                ],
                [
                    'if',
                    ['!=', mslot, 0],
                    [
                        progn,
                        [
                            'call-void',
                            "rt_acr_mag_push",
                            mslot,
                            b,
                            0,
                            8,
                            lk,
                            ['+', ['sym-addr', "acr_cblk_batches"], [shl, cls, 3]]
                        ],
                        [ret]
                    ]
                ],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', b], 0, [load, i64, ['i64->ptr', fp], 0]],
                [store, i64, ['i64->ptr', fp], 0, b],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ],
        [
            routine,
            "rt_acr_nz_range",
            [[p, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[i, i64, 0], [c, i64, 0]],
                [
                    while,
                    ['<', i, n],
                    ['if', ['!=', [loadx, i64, ['i64->ptr', p], i, 8, 0], 0], ['set!', c, ['+', c, 1]]],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, c]
            ]
        ],
        [
            routine,
            "rt_acr_snap_nnz",
            [[tc, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                ret,
                [
                    '+',
                    [
                        '+',
                        ['+', [call, "rt_acr_nz_range", ['+', tc, 122880], 14], [call, "rt_acr_nz_range", ['+', tc, 8], 63]],
                        [
                            '+',
                            [call, "rt_acr_nz_range", ['+', tc, 63392], 4],
                            [call, "rt_acr_nz_range", ['+', tc, 65472], 8]
                        ]
                    ],
                    [call, "rt_acr_nz_range", ['+', tc, 69632], 21]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_spk_pack",
            [[p, i64], [n, i64], [bm, i64], [bit0, i64], [d, i64], [lim, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', d, 0], [ret, 0]],
            [
                'let',
                [[i, i64, 0], [q, i64, d]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let',
                        [[v, i64, [loadx, i64, ['i64->ptr', p], i, 8, 0]]],
                        [
                            'if',
                            ['!=', v, 0],
                            [
                                'let*',
                                [[bit, i64, ['+', bit0, i]], [wp, i64, ['+', bm, [shl, [shr, bit, 6], 3]]]],
                                ['if', ['u>', ['+', q, 8], lim], [ret, 0]],
                                [
                                    store,
                                    i64,
                                    ['i64->ptr', wp],
                                    0,
                                    ['or', [load, i64, ['i64->ptr', wp], 0], [shl, 1, ['and', bit, 63]]]
                                ],
                                [store, i64, ['i64->ptr', q], 0, v],
                                ['set!', q, ['+', q, 8]]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, q]
            ]
        ],
        [
            routine,
            "rt_acr_spk_unpack",
            [[p, i64], [n, i64], [bm, i64], [bit0, i64], [q0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[i, i64, 0], [q, i64, q0]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let',
                        [[bit, i64, ['+', bit0, i]]],
                        [
                            'if',
                            [
                                '!=',
                                [
                                    'and',
                                    [load, i64, ['i64->ptr', ['+', bm, [shl, [shr, bit, 6], 3]]], 0],
                                    [shl, 1, ['and', bit, 63]]
                                ],
                                0
                            ],
                            [
                                progn,
                                [storex, i64, ['i64->ptr', p], i, 8, 0, [load, i64, ['i64->ptr', q], 0]],
                                ['set!', q, ['+', q, 8]]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, q]
            ]
        ],
        [
            routine,
            "rt_acr_snap_sparse",
            [[tc, i64], [s, i64], [restore, i64], [lim, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['==', restore, 0],
                [
                    progn,
                    [store, i64, ['i64->ptr', s], 0, 0],
                    [store, i64, ['i64->ptr', s], 8, 0],
                    [
                        'let*',
                        [
                            [d0, i64, [call, "rt_acr_spk_pack", ['+', tc, 122880], 14, s, 0, ['+', s, 16], lim]],
                            [d1, i64, [call, "rt_acr_spk_pack", ['+', tc, 8], 63, s, 14, d0, lim]],
                            [d2, i64, [call, "rt_acr_spk_pack", ['+', tc, 63392], 4, s, 77, d1, lim]],
                            [d3, i64, [call, "rt_acr_spk_pack", ['+', tc, 65472], 8, s, 81, d2, lim]]
                        ],
                        [ret, [call, "rt_acr_spk_pack", ['+', tc, 69632], 21, s, 89, d3, lim]]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [q0, i64, [call, "rt_acr_spk_unpack", ['+', tc, 122880], 14, s, 0, ['+', s, 16]]],
                    [q1, i64, [call, "rt_acr_spk_unpack", ['+', tc, 8], 63, s, 14, q0]],
                    [q2, i64, [call, "rt_acr_spk_unpack", ['+', tc, 63392], 4, s, 77, q1]],
                    [q3, i64, [call, "rt_acr_spk_unpack", ['+', tc, 65472], 8, s, 81, q2]],
                    [q4, i64, [call, "rt_acr_spk_unpack", ['+', tc, 69632], 21, s, 89, q3]]
                ],
                [store, i64, ['i64->ptr', tc], 0, tc],
                [ret, q4]
            ]
        ],
        [
            routine,
            "rt_acr_stk_detach",
            [[act, i64], [atc, i64], [blk, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [stk, i64, [load, i64, ['i64->ptr', act], 40]],
                    [top, i64, ['+', ['+', stk, [load, i64, ['i64->ptr', act], 48]], 2560]],
                    [srsp, i64, [load, i64, ['i64->ptr', act], 24]],
                    [used, i64, ['-', top, srsp]],
                    [prev, i64, srsp],
                    [fp, i64, [load, i64, ['i64->ptr', ['+', srsp, ['if', ['==', ['arch-id'], 0], 40, 0]]], 0]],
                    [sv, i64, [load, i64, ['i64->ptr', ['+', atc, 122920]], 0]],
                    [cap, i64, [shl, ['+', [load, i64, ['i64->ptr', blk], 0], 1], 6]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', [load, i64, ['i64->ptr', blk], 24], 0],
                        ['!=', [load, i64, ['i64->ptr', atc], 128], 0]
                    ],
                    [ret, 0]
                ],
                ['if', ['or', ['<=', used, 0], ['>', used, 4096], ['!=', ['and', used, 7], 0]], [ret, 0]],
                ['if', ['or', ['u<', sv, srsp], ['u>', ['+', sv, 48], top]], [ret, 0]],
                [
                    while,
                    ['!=', fp, 0],
                    ['if', ['or', ['!=', ['and', fp, 7], 0], ['u<=', fp, prev], ['u>', ['+', fp, 16], top]], [ret, 0]],
                    ['set!', prev, fp],
                    ['set!', fp, [load, i64, ['i64->ptr', fp], 0]]
                ],
                ['if', ['u>', ['+', ['+', 96, [load, i64, ['i64->ptr', blk], 16]], used], cap], [ret, 0]],
                [
                    'let*',
                    [
                        [soff, i64, ['+', 64, ['and', ['+', [load, i64, ['i64->ptr', blk], 16], 15], -16]]],
                        [
                            send,
                            i64,
                            [call, "rt_acr_snap_sparse", atc, ['+', blk, soff], 0, ['+', blk, ['and', ['-', cap, used], -16]]]
                        ]
                    ],
                    ['if', ['==', send, 0], [ret, 0]],
                    [
                        'let',
                        [[stoff, i64, ['and', ['+', ['-', send, blk], 15], -16]]],
                        [memcpy, ['i64->ptr', ['+', blk, stoff]], ['i64->ptr', srsp], used],
                        [store, i64, ['i64->ptr', blk], 32, used],
                        [store, i64, ['i64->ptr', blk], 40, top],
                        [store, i64, ['i64->ptr', blk], 48, soff],
                        [store, i64, ['i64->ptr', blk], 56, stoff],
                        [store, i64, ['i64->ptr', blk], 24, 1],
                        ['call-void', "rt_acr_cblk_shrink", blk, [shr, ['-', ['+', stoff, used], 1], 6]],
                        [ret, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_snap_word",
            [[s, i64], [idx, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[i, i64, 0], [q, i64, ['+', s, 16]]],
                [
                    while,
                    ['<', i, idx],
                    [
                        'if',
                        [
                            '!=',
                            ['and', [load, i64, ['i64->ptr', ['+', s, [shl, [shr, i, 6], 3]]], 0], [shl, 1, ['and', i, 63]]],
                            0
                        ],
                        ['set!', q, ['+', q, 8]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    'if',
                    [
                        '==',
                        ['and', [load, i64, ['i64->ptr', ['+', s, [shl, [shr, idx, 6], 3]]], 0], [shl, 1, ['and', idx, 63]]],
                        0
                    ],
                    [ret, 0]
                ],
                [ret, [load, i64, ['i64->ptr', q], 0]]
            ]
        ],
        [
            routine,
            "rt_acr_stk_drop",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [blk, i64, [load, i64, ['i64->ptr', act], 248]],
                    [sn, i64, ['+', blk, [load, i64, ['i64->ptr', blk], 48]]],
                    [os, i64, [call, "rt_acr_snap_word", sn, 18]],
                    [oe, i64, [call, "rt_acr_snap_word", sn, 19]]
                ],
                ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['sys-void', munmap, os, ['-', oe, os]]],
                [store, i64, ['i64->ptr', act], 248, 0],
                ['call-void', "rt_acr_cblk_free", blk]
            ]
        ],
        [
            routine,
            "rt_acr_stk_attach",
            [[act, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [blk, i64, [load, i64, ['i64->ptr', act], 248]],
                    [
                        ntc,
                        i64,
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', ['sym-addr', "acr_sim_tc_oom"]], 0], 0],
                            [call, "rt_acr_tc_alloc"],
                            0
                        ]
                    ]
                ],
                ['if', ['==', ntc, 0], [progn, ['call-void', "rt_acr_stk_drop", act], [ret, 0]]],
                [
                    'let-mv',
                    [[stk, i64], ['_tc0', i64], [ns, i64], [rb, i64]],
                    [call, "rt_acr_alloc_actor_region"],
                    [
                        'if',
                        ['==', stk, 0],
                        [progn, ['call-void', "rt_acr_tc_put", ntc], ['call-void', "rt_acr_stk_drop", act], [ret, 0]]
                    ],
                    [
                        'let*',
                        [
                            [ssz, i64, [load, i64, ['i64->ptr', act], 48]],
                            [top, i64, ['+', ['+', stk, ssz], 2560]],
                            [used, i64, [load, i64, ['i64->ptr', blk], 32]],
                            [otop, i64, [load, i64, ['i64->ptr', blk], 40]],
                            [ostk, i64, ['-', ['-', otop, 2560], ssz]],
                            [delta, i64, ['-', top, otop]],
                            [srsp, i64, ['+', [load, i64, ['i64->ptr', act], 24], delta]],
                            [nsz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]],
                            [x64, i64, ['if', ['==', ['arch-id'], 0], 1, 0]],
                            [slot, i64, ['+', srsp, ['if', ['!=', x64, 0], 40, 0]]]
                        ],
                        ['call-void', "rt_acr_clear_tc", ntc],
                        [call, "rt_acr_snap_sparse", ntc, ['+', blk, [load, i64, ['i64->ptr', blk], 48]], 1, 0],
                        [
                            memcpy,
                            ['i64->ptr', ['-', top, used]],
                            ['i64->ptr', ['+', blk, [load, i64, ['i64->ptr', blk], 56]]],
                            used
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let',
                                [[ofp, i64, [load, i64, ['i64->ptr', slot], 0]]],
                                ['if', ['==', ofp, 0], [break]],
                                [store, i64, ['i64->ptr', slot], 0, ['+', ofp, delta]],
                                ['set!', slot, ['+', ofp, delta]]
                            ]
                        ],
                        [
                            'let',
                            [
                                [sv, i64, [load, i64, ['i64->ptr', ['+', ntc, 122920]], 0]],
                                [mvm, i64, [load, i64, ['i64->ptr', ['+', ntc, 224]], 0]]
                            ],
                            [store, i64, ['i64->ptr', ['+', ntc, 122920]], 0, ['+', sv, delta]],
                            [
                                'if',
                                ['and', ['u>=', mvm, ostk], ['u<', mvm, otop]],
                                [store, i64, ['i64->ptr', ['+', ntc, 224]], 0, ['+', mvm, delta]]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', ntc, 16]], 0, ns],
                        [store, i64, ['i64->ptr', ['+', ntc, 24]], 0, ['+', ns, nsz]],
                        [store, i64, ['i64->ptr', ['+', ntc, 120]], 0, rb],
                        [
                            store,
                            i64,
                            ['i64->ptr', ['+', ntc, 504]],
                            0,
                            ['+', stk, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_guard_bytes"]], 0]]
                        ],
                        [store, i64, ['i64->ptr', ['+', srsp, ['if', ['!=', x64, 0], 24, 80]]], 0, ns],
                        [store, i64, ['i64->ptr', ['+', srsp, ['if', ['!=', x64, 0], 16, 72]]], 0, ['+', ns, nsz]],
                        [store, i64, ['i64->ptr', blk], 24, 0],
                        [store, i64, ['i64->ptr', act], 24, srsp],
                        [store, i64, ['i64->ptr', act], 40, stk],
                        ['store-rel', i64, ['i64->ptr', act], 32, ntc],
                        [ret, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_sarg_try_inline",
            [[args, val]],
            '->',
            [i64, i64, i64],
            [attrs, noguard],
            [
                'let',
                [[aw, i64, ['val->i64', args]]],
                ['if', ['==', aw, 7], [ret, 0, 0, 0]],
                ['if', ['!=', ['and', aw, 7], 1], [ret, -1, 0, 0]],
                [
                    'let*',
                    [
                        [true_w, i64, ['val->i64', [true]]],
                        [a0, i64, [load, i64, ['i64->ptr', ['-', aw, 1]], 8]],
                        [tl1, i64, [load, i64, ['i64->ptr', ['-', aw, 1]], 16]],
                        [w0, i64, 0],
                        [p0, i64, 0]
                    ],
                    [
                        'if',
                        ['or', ['==', ['and', a0, 7], 0], ['==', ['and', a0, 7], 3], ['==', a0, 7], ['==', a0, true_w]],
                        ['set!', w0, ['if', ['==', a0, true_w], 6, a0]],
                        [
                            'if',
                            [
                                'and',
                                ['==', ['and', a0, 7], 5],
                                ['==', ['and', [load, i64, ['i64->ptr', ['-', a0, 5]], 0], 248], 72]
                            ],
                            [progn, ['set!', w0, [load, i64, ['i64->ptr', ['-', a0, 5]], 8]], ['set!', p0, 4]],
                            [ret, -1, 0, 0]
                        ]
                    ],
                    ['if', ['==', tl1, 7], [ret, ['or', 1, p0], w0, 0]],
                    ['if', ['!=', ['and', tl1, 7], 1], [ret, -1, 0, 0]],
                    [
                        'let',
                        [[tl2, i64, [load, i64, ['i64->ptr', ['-', tl1, 1]], 16]]],
                        ['if', ['!=', tl2, 7], [ret, -1, 0, 0]],
                        [
                            'let',
                            [[a1, i64, [load, i64, ['i64->ptr', ['-', tl1, 1]], 8]], [w1, i64, 0], [p1, i64, 0]],
                            [
                                'if',
                                ['or', ['==', ['and', a1, 7], 0], ['==', ['and', a1, 7], 3], ['==', a1, 7], ['==', a1, true_w]],
                                ['set!', w1, ['if', ['==', a1, true_w], 6, a1]],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', ['and', a1, 7], 5],
                                        ['==', ['and', [load, i64, ['i64->ptr', ['-', a1, 5]], 0], 248], 72]
                                    ],
                                    [progn, ['set!', w1, [load, i64, ['i64->ptr', ['-', a1, 5]], 8]], ['set!', p1, 8]],
                                    [ret, -1, 0, 0]
                                ]
                            ],
                            [ret, ['or', ['or', 2, p0], p1], w0, w1]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_sarg_compact",
            [[m, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u<=', m, 15], [ret, m]],
            [
                'let*',
                [[fl, i64, [load, i64, ['i64->ptr', m], 16]], [plen, i64, ['and', fl, 4294967295]]],
                ['if', ['or', ['!=', [shr, fl, 32], 0], ['u>', plen, 232]], [ret, m]],
                [
                    'let',
                    [
                        [lk, i64, ['sym-addr', "acr_sarg_lock"]],
                        [fp, i64, ['sym-addr', "acr_sarg_free"]],
                        [slot, i64, [call, "rt_acr_mag_slot", 124048]],
                        [c, i64, 0]
                    ],
                    [
                        'if',
                        ['!=', slot, 0],
                        ['set!', c, [call, "rt_acr_mag_pop", slot, 0, 16, lk, ['sym-addr', "acr_sarg_batches"]]]
                    ],
                    [
                        'if',
                        ['==', c, 0],
                        [
                            progn,
                            ['call-void', "rt_spin_lock", lk],
                            ['set!', c, [call, "rt_acr_glob_pop", fp, ['sym-addr', "acr_sarg_batches"], 0, 16]],
                            [
                                'if',
                                ['==', c, 0],
                                [
                                    'let',
                                    [
                                        [p, i64, [load, i64, ['i64->ptr', ['sym-addr', "acr_sarg_ptr"]], 0]],
                                        [e, i64, [load, i64, ['i64->ptr', ['sym-addr', "acr_sarg_end"]], 0]]
                                    ],
                                    [
                                        'if',
                                        ['or', ['==', p, 0], ['u>', ['+', p, 256], e]],
                                        [
                                            'let',
                                            [[nm, i64, [sys, mmap, 0, 1048576, 3, 34, -1, 0]]],
                                            [
                                                'if',
                                                ['or', ['<=', nm, 0], ['u>', nm, -4096]],
                                                [progn, ['call-void', "rt_spin_unlock", lk], [ret, m]]
                                            ],
                                            ['set!', p, nm],
                                            [store, i64, ['i64->ptr', ['sym-addr', "acr_sarg_end"]], 0, ['+', nm, 1048576]]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ['sym-addr', "acr_sarg_ptr"]], 0, ['+', p, 256]],
                                    ['set!', c, p]
                                ]
                            ],
                            ['call-void', "rt_spin_unlock", lk]
                        ]
                    ],
                    [store, i64, ['i64->ptr', c], 0, 0],
                    [store, i64, ['i64->ptr', c], 8, 256],
                    [store, i64, ['i64->ptr', c], 16, fl],
                    [memcpy, ['i64->ptr', ['+', c, 24]], ['i64->ptr', ['+', m, 24]], plen],
                    ['call-void', "rt_w2p_msg_free", m],
                    [ret, c]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_sarg_free",
            [[m, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['u<=', m, 15], [ret]],
            ['if', ['!=', [load, i64, ['i64->ptr', m], 8], 256], [tailcall, "rt_w2p_msg_free", m]],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_sarg_lock"]],
                    [fp, i64, ['sym-addr', "acr_sarg_free"]],
                    [slot, i64, [call, "rt_acr_mag_slot", 124048]]
                ],
                [
                    'if',
                    ['!=', slot, 0],
                    [
                        progn,
                        ['call-void', "rt_acr_mag_push", slot, m, 0, 16, lk, ['sym-addr', "acr_sarg_batches"]],
                        [ret]
                    ]
                ],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', m], 0, [load, i64, ['i64->ptr', fp], 0]],
                [store, i64, ['i64->ptr', fp], 0, m],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ],
        [
            routine,
            "rt_acr_mag_slot",
            [[off, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]]],
                ['if', ['==', w, 0], [ret, 0]],
                [ret, ['+', [load, i64, ['i64->ptr', w], 48], off]]
            ]
        ],
        [
            routine,
            "rt_acr_mag_pop",
            [[slot, i64], [link, i64], [blink, i64], [glock, i64], [gbatch, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[h, i64, [load, i64, ['i64->ptr', slot], 0]]],
                [
                    'if',
                    ['!=', h, 0],
                    [
                        progn,
                        [store, i64, ['i64->ptr', slot], 0, [load, i64, ['i64->ptr', ['+', h, link]], 0]],
                        [store, i64, ['i64->ptr', slot], 8, ['-', [load, i64, ['i64->ptr', slot], 8], 1]],
                        [ret, h]
                    ]
                ]
            ],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', gbatch], 0], 0], [ret, 0]],
            ['call-void', "rt_spin_lock", glock],
            [
                'let',
                [[b, i64, [load, i64, ['i64->ptr', gbatch], 0]]],
                [
                    'if',
                    ['!=', b, 0],
                    [
                        progn,
                        [store, i64, ['i64->ptr', gbatch], 0, [load, i64, ['i64->ptr', ['+', b, blink]], 0]],
                        [
                            'if',
                            ['==', gbatch, ['sym-addr', "acr_slab_batches"]],
                            ['call-void', "rt_acr_slab_warm_add_locked", -32]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", glock],
                ['if', ['==', b, 0], [ret, 0]],
                [store, i64, ['i64->ptr', slot], 0, [load, i64, ['i64->ptr', ['+', b, link]], 0]],
                [store, i64, ['i64->ptr', slot], 8, 31],
                [ret, b]
            ]
        ],
        [
            routine,
            "rt_acr_mag_push",
            [[slot, i64], [node, i64], [link, i64], [blink, i64], [glock, i64], [gbatch, i64]],
            '->',
            nil,
            [attrs, noguard],
            [store, i64, ['i64->ptr', ['+', node, link]], 0, [load, i64, ['i64->ptr', slot], 0]],
            [store, i64, ['i64->ptr', slot], 0, node],
            [
                'let',
                [[c, i64, ['+', [load, i64, ['i64->ptr', slot], 8], 1]]],
                ['if', ['<', c, 64], [progn, [store, i64, ['i64->ptr', slot], 8, c], [ret]]],
                [
                    'let',
                    [[last, i64, node], [i, i64, 1]],
                    [
                        while,
                        ['<', i, 32],
                        ['set!', last, [load, i64, ['i64->ptr', ['+', last, link]], 0]],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [store, i64, ['i64->ptr', slot], 0, [load, i64, ['i64->ptr', ['+', last, link]], 0]],
                    [store, i64, ['i64->ptr', slot], 8, 32],
                    [store, i64, ['i64->ptr', ['+', last, link]], 0, 0],
                    ['call-void', "rt_spin_lock", glock],
                    [store, i64, ['i64->ptr', ['+', node, blink]], 0, [load, i64, ['i64->ptr', gbatch], 0]],
                    [store, i64, ['i64->ptr', gbatch], 0, node],
                    [
                        'if',
                        ['==', gbatch, ['sym-addr', "acr_slab_batches"]],
                        ['call-void', "rt_acr_slab_warm_add_locked", 32]
                    ],
                    ['call-void', "rt_spin_unlock", glock]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_desc_alloc",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_desc_lock"]],
                    [pp, i64, ['sym-addr', "acr_desc_ptr"]],
                    [pe, i64, ['sym-addr', "acr_desc_end"]],
                    [fp, i64, ['sym-addr', "acr_desc_free"]],
                    [slot, i64, [call, "rt_acr_mag_slot", 124032]]
                ],
                [
                    'if',
                    ['!=', slot, 0],
                    [
                        'let',
                        [[mp, i64, [call, "rt_acr_mag_pop", slot, 160, 168, lk, ['sym-addr', "acr_desc_batches"]]]],
                        [
                            'if',
                            ['!=', mp, 0],
                            [progn, ['call-void', "rt_acr_clear_desc", mp], [store, i64, ['i64->ptr', mp], 208, 1], [ret, mp]]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[free, i64, [call, "rt_acr_glob_pop", fp, ['sym-addr', "acr_desc_batches"], 160, 168]]],
                    [
                        'if',
                        ['!=', free, 0],
                        [
                            progn,
                            ['call-void', "rt_spin_unlock", lk],
                            ['call-void', "rt_acr_clear_desc", free],
                            [store, i64, ['i64->ptr', free], 208, 1],
                            [ret, free]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [p, i64, [load, i64, ['i64->ptr', pp], 0]],
                        [e, i64, [load, i64, ['i64->ptr', pe], 0]],
                        [want, i64, ['if', ['!=', slot, 0], 8192, 256]]
                    ],
                    [
                        'if',
                        ['or', ['==', p, 0], ['u>', ['+', p, want], e]],
                        [
                            'let',
                            [[m, i64, [sys, mmap, 0, 1048576, 3, 34, -1, 0]]],
                            [
                                'if',
                                ['or', ['<=', m, 0], ['u>', m, -4096]],
                                [progn, ['call-void', "rt_spin_unlock", lk], [ret, 0]]
                            ],
                            ['set!', p, m],
                            ['set!', e, ['+', m, 1048576]],
                            [store, i64, ['i64->ptr', pe], 0, e]
                        ]
                    ],
                    [store, i64, ['i64->ptr', pp], 0, ['+', p, want]],
                    ['call-void', "rt_spin_unlock", lk],
                    [
                        'if',
                        ['!=', slot, 0],
                        [
                            'let',
                            [[i, i64, 1]],
                            [
                                while,
                                ['<', i, 32],
                                [
                                    'let',
                                    [[d, i64, ['+', p, ['*', i, 256]]]],
                                    [store, i64, ['i64->ptr', d], 160, ['if', ['<', i, 31], ['+', d, 256], 0]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [store, i64, ['i64->ptr', slot], 0, ['+', p, 256]],
                            [store, i64, ['i64->ptr', slot], 8, 31]
                        ]
                    ],
                    [store, i64, ['i64->ptr', p], 208, 1],
                    [ret, p]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_desc_recycle",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_desc_lock"]],
                    [fp, i64, ['sym-addr', "acr_desc_free"]],
                    [slot, i64, [call, "rt_acr_mag_slot", 124032]]
                ],
                [
                    'if',
                    ['!=', slot, 0],
                    [
                        progn,
                        ['call-void', "rt_acr_mag_push", slot, act, 160, 168, lk, ['sym-addr', "acr_desc_batches"]],
                        [ret]
                    ]
                ],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', act], 160, [load, i64, ['i64->ptr', fp], 0]],
                [store, i64, ['i64->ptr', fp], 0, act],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ],
        [
            routine,
            "rt_acr_tbl_ensure",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[tp, i64, ['sym-addr', "acr_tbl_ptr"]], [tbl, i64, ['load-acq', i64, ['i64->ptr', tp], 0]]],
                ['if', ['!=', tbl, 0], [ret, tbl]],
                [
                    'let',
                    [[lk, i64, ['sym-addr', "acr_tbl_lock"]]],
                    ['call-void', "rt_spin_lock", lk],
                    ['set!', tbl, ['load-acq', i64, ['i64->ptr', tp], 0]],
                    ['if', ['!=', tbl, 0], [progn, ['call-void', "rt_spin_unlock", lk], [ret, tbl]]],
                    [
                        'let',
                        [[m, i64, [sys, mmap, 0, 540672, 3, 34, -1, 0]]],
                        [
                            'if',
                            ['or', ['<=', m, 0], ['u>', m, -4096]],
                            [progn, ['call-void', "rt_spin_unlock", lk], ['call-void', "rt_gc_oom"], [ret, 0]]
                        ],
                        ['store-rel', i64, ['i64->ptr', tp], 0, m],
                        ['call-void', "rt_spin_unlock", lk],
                        [ret, m]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tbl_insert",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tbl, i64, [call, "rt_acr_tbl_ensure"]]],
                ['if', ['==', tbl, 0], [ret]],
                [
                    'let*',
                    [
                        [lid, i64, ['and', [load, i64, ['i64->ptr', act], 0], 4294967295]],
                        [bkt, i64, ['and', lid, 65535]],
                        [lk, i64, ['+', ['+', tbl, 524288], [shl, ['and', bkt, 255], 6]]]
                    ],
                    ['call-void', "rt_spin_lock", lk],
                    [
                        'let',
                        [[bkts, ptr, ['i64->ptr', tbl]]],
                        [store, i64, ['i64->ptr', act], 160, [loadx, i64, bkts, bkt, 8, 0]],
                        [storex, i64, bkts, bkt, 8, 0, act]
                    ],
                    ['call-void', "rt_spin_unlock", lk]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tbl_lookup",
            [[local_id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['==', local_id, 1],
                [
                    'let',
                    [[main, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_main_act"]], 0]]],
                    ['if', ['!=', main, 0], [xadd, i64, ['i64->ptr', main], 208, 1]],
                    [ret, main]
                ]
            ],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tbl_ptr"]], 0]]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [
                    'let*',
                    [
                        [lid, i64, ['and', local_id, 4294967295]],
                        [bkt, i64, ['and', lid, 65535]],
                        [lk, i64, ['+', ['+', tbl, 524288], [shl, ['and', bkt, 255], 6]]]
                    ],
                    ['call-void', "rt_spin_lock", lk],
                    [
                        'let',
                        [[cur, i64, [loadx, i64, ['i64->ptr', tbl], bkt, 8, 0]]],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', cur], 0], lid],
                                [progn, [xadd, i64, ['i64->ptr', cur], 208, 1], ['call-void', "rt_spin_unlock", lk], [ret, cur]]
                            ],
                            ['set!', cur, [load, i64, ['i64->ptr', cur], 160]]
                        ],
                        ['call-void', "rt_spin_unlock", lk],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tbl_unlink",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tbl_ptr"]], 0]]],
                ['if', ['==', tbl, 0], [ret]],
                [
                    'let*',
                    [
                        [lid, i64, ['and', [load, i64, ['i64->ptr', act], 0], 4294967295]],
                        [bkt, i64, ['and', lid, 65535]],
                        [lk, i64, ['+', ['+', tbl, 524288], [shl, ['and', bkt, 255], 6]]]
                    ],
                    ['call-void', "rt_spin_lock", lk],
                    [
                        'let',
                        [[cur, i64, [loadx, i64, ['i64->ptr', tbl], bkt, 8, 0]], [prev, i64, 0]],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 160]]],
                                [
                                    'if',
                                    ['==', cur, act],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['==', prev, 0],
                                            [storex, i64, ['i64->ptr', tbl], bkt, 8, 0, nxt],
                                            [store, i64, ['i64->ptr', prev], 160, nxt]
                                        ],
                                        [store, i64, ['i64->ptr', act], 160, 0],
                                        [break]
                                    ]
                                ],
                                ['set!', prev, cur],
                                ['set!', cur, nxt]
                            ]
                        ]
                    ],
                    ['call-void', "rt_spin_unlock", lk]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_runq_push_locked",
            [[w, i64], [act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[wp, ptr, ['i64->ptr', w]], [ap, ptr, ['i64->ptr', act]]],
                [store, i64, ap, 56, 0],
                [store, i64, wp, 152, ['+', [load, i64, wp, 152], 1]],
                [
                    'let',
                    [[tl, i64, [load, i64, wp, 16]]],
                    [
                        'if',
                        ['==', tl, 0],
                        [progn, [store, i64, wp, 8, act], [store, i64, wp, 16, act]],
                        [progn, [store, i64, ['i64->ptr', tl], 56, act], [store, i64, wp, 16, act]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_theap_up",
            [[h, i64], [i, i64], [dl, i64], [act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[hp, ptr, ['i64->ptr', h]], [j, i64, i]],
                [
                    while,
                    ['>', j, 0],
                    [
                        'let*',
                        [[p, i64, [shr, ['-', j, 1], 1]], [pdl, i64, [loadx, i64, hp, [shl, p, 1], 8, 16]]],
                        ['if', ['<=', pdl, dl], [break]],
                        [
                            'let',
                            [[pact, i64, [loadx, i64, hp, [shl, p, 1], 8, 24]]],
                            [storex, i64, hp, [shl, j, 1], 8, 16, pdl],
                            [storex, i64, hp, [shl, j, 1], 8, 24, pact],
                            [store, i64, ['i64->ptr', pact], 136, j]
                        ],
                        ['set!', j, p]
                    ]
                ],
                [storex, i64, hp, [shl, j, 1], 8, 16, dl],
                [storex, i64, hp, [shl, j, 1], 8, 24, act],
                [store, i64, ['i64->ptr', act], 136, j]
            ]
        ],
        [
            routine,
            "rt_acr_theap_down",
            [[h, i64], [i, i64], [dl, i64], [act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[hp, ptr, ['i64->ptr', h]], [n, i64, [load, i64, ['i64->ptr', h], 0]], [j, i64, i]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[c, i64, ['+', [shl, j, 1], 1]]],
                        ['if', ['>=', c, n], [break]],
                        [
                            'let',
                            [[cdl, i64, [loadx, i64, hp, [shl, c, 1], 8, 16]]],
                            [
                                'if',
                                ['<', ['+', c, 1], n],
                                [
                                    'let',
                                    [[c2dl, i64, [loadx, i64, hp, [shl, ['+', c, 1], 1], 8, 16]]],
                                    ['if', ['<', c2dl, cdl], [progn, ['set!', c, ['+', c, 1]], ['set!', cdl, c2dl]]]
                                ]
                            ],
                            ['if', ['>=', cdl, dl], [break]],
                            [
                                'let',
                                [[cact, i64, [loadx, i64, hp, [shl, c, 1], 8, 24]]],
                                [storex, i64, hp, [shl, j, 1], 8, 16, cdl],
                                [storex, i64, hp, [shl, j, 1], 8, 24, cact],
                                [store, i64, ['i64->ptr', cact], 136, j]
                            ],
                            ['set!', j, c]
                        ]
                    ]
                ],
                [storex, i64, hp, [shl, j, 1], 8, 16, dl],
                [storex, i64, hp, [shl, j, 1], 8, 24, act],
                [store, i64, ['i64->ptr', act], 136, j]
            ]
        ],
        [
            routine,
            "rt_acr_theap_delete",
            [[h, i64], [i, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[hp, ptr, ['i64->ptr', h]], [last, i64, ['-', [load, i64, hp, 0], 1]]],
                [store, i64, hp, 0, last],
                [
                    'if',
                    ['!=', i, last],
                    [
                        'let',
                        [
                            [ldl, i64, [loadx, i64, hp, [shl, last, 1], 8, 16]],
                            [lact, i64, [loadx, i64, hp, [shl, last, 1], 8, 24]]
                        ],
                        [
                            'if',
                            ['and', ['>', i, 0], ['<', ldl, [loadx, i64, hp, [shl, [shr, ['-', i, 1], 1], 1], 8, 16]]],
                            ['call-void', "rt_acr_theap_up", h, i, ldl, lact],
                            ['call-void', "rt_acr_theap_down", h, i, ldl, lact]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_timer_insert_locked",
            [[w, i64], [act, i64], [dl, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[h, i64, [load, i64, ['i64->ptr', w], 24]]],
                [
                    'if',
                    ['or', ['==', h, 0], ['>=', [load, i64, ['i64->ptr', h], 0], [load, i64, ['i64->ptr', h], 8]]],
                    [
                        'let*',
                        [
                            [ocap, i64, ['if', ['==', h, 0], 0, [load, i64, ['i64->ptr', h], 8]]],
                            [obytes, i64, ['+', [shl, ocap, 4], 16]],
                            [nbytes, i64, ['if', ['==', h, 0], 4096, [shl, obytes, 1]]],
                            [m, i64, [sys, mmap, 0, nbytes, 3, 34, -1, 0]]
                        ],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                        [
                            'if',
                            ['!=', h, 0],
                            [
                                progn,
                                [memcpy, ['i64->ptr', m], ['i64->ptr', h], ['+', [shl, [load, i64, ['i64->ptr', h], 0], 4], 16]],
                                ['sys-void', munmap, h, obytes]
                            ]
                        ],
                        [store, i64, ['i64->ptr', m], 8, ['-', [shr, nbytes, 4], 1]],
                        [store, i64, ['i64->ptr', w], 24, m],
                        ['set!', h, m]
                    ]
                ],
                [xadd, i64, ['i64->ptr', act], 208, 1],
                [store, i64, ['i64->ptr', act], 144, 1],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', h], 0]]],
                    [store, i64, ['i64->ptr', h], 0, ['+', n, 1]],
                    ['call-void', "rt_acr_theap_up", h, n, dl, act]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_timer_update_locked",
            [[w, i64], [act, i64], [dl, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [h, i64, [load, i64, ['i64->ptr', w], 24]],
                    [i, i64, [load, i64, ['i64->ptr', act], 136]],
                    [old, i64, [loadx, i64, ['i64->ptr', h], [shl, i, 1], 8, 16]]
                ],
                [
                    'if',
                    ['<', dl, old],
                    ['call-void', "rt_acr_theap_up", h, i, dl, act],
                    ['call-void', "rt_acr_theap_down", h, i, dl, act]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_timer_remove_locked",
            [[w, i64], [act, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', [load, i64, ['i64->ptr', act], 144], 0], [ret]],
            [
                'let*',
                [[h, i64, [load, i64, ['i64->ptr', w], 24]], [i, i64, [load, i64, ['i64->ptr', act], 136]]],
                [
                    'if',
                    [
                        'or',
                        ['==', h, 0],
                        ['u>=', i, [load, i64, ['i64->ptr', h], 0]],
                        ['!=', [loadx, i64, ['i64->ptr', h], [shl, i, 1], 8, 24], act]
                    ],
                    [progn, ['sys-void', exit_group, 125], [ret]]
                ],
                ['call-void', "rt_acr_theap_delete", h, i],
                [store, i64, ['i64->ptr', act], 144, 0],
                [store, i64, ['i64->ptr', act], 136, 0],
                ['call-void', "rt_acr_desc_release", act]
            ]
        ],
        [
            routine,
            "rt_acr_runq_dec_locked",
            [[w, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[l, i64, ['-', [load, i64, ['i64->ptr', w], 152], n]]],
                [store, i64, ['i64->ptr', w], 152, l],
                [
                    'if',
                    ['==', l, 0],
                    ['store-rel', i64, ['i64->ptr', w], 160, ['+', [load, i64, ['i64->ptr', w], 160], 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_pop_ready",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wp, ptr, ['i64->ptr', w]], [sim, i64, [load, i64, ['i64->ptr', w], 184]]],
                [
                    'if',
                    ['==', sim, 0],
                    [
                        'let',
                        [[act, i64, [load, i64, wp, 80]]],
                        [
                            'if',
                            ['!=', act, 0],
                            [store, i64, wp, 80, 0],
                            [
                                progn,
                                ['set!', act, [load, i64, wp, 8]],
                                [
                                    'if',
                                    ['!=', act, 0],
                                    [
                                        'let',
                                        [[nxt, i64, [load, i64, ['i64->ptr', act], 56]]],
                                        [store, i64, wp, 8, nxt],
                                        [store, i64, wp, 152, ['-', [load, i64, wp, 152], 1]],
                                        ['if', ['==', [load, i64, wp, 152], 0], ['store-rel', i64, wp, 160, ['+', [load, i64, wp, 160], 1]]],
                                        ['if', ['==', nxt, 0], [store, i64, wp, 16, 0]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', act, 0],
                            [progn, [store, i64, ['i64->ptr', act], 56, 0], [store, i64, ['i64->ptr', act], 16, 1]]
                        ],
                        [ret, act]
                    ]
                ],
                [
                    'let',
                    [[rn, i64, [load, i64, wp, 80]]],
                    [
                        'if',
                        ['!=', rn, 0],
                        [progn, [store, i64, wp, 80, 0], ['call-void', "rt_acr_runq_push_locked", w, rn]]
                    ]
                ],
                [
                    'let',
                    [[head, i64, [load, i64, wp, 8]]],
                    ['if', ['==', head, 0], [ret, 0]],
                    [
                        'let',
                        [[qlen, i64, 0], [cur, i64, head]],
                        [
                            while,
                            ['!=', cur, 0],
                            ['set!', qlen, ['+', qlen, 1]],
                            ['set!', cur, [load, i64, ['i64->ptr', cur], 56]]
                        ],
                        [
                            'let',
                            [[pick, i64, [urem, [call, "rt_acr_sim_rand"], qlen]], [prev, i64, 0]],
                            ['set!', cur, head],
                            [
                                while,
                                ['>', pick, 0],
                                ['set!', prev, cur],
                                ['set!', cur, [load, i64, ['i64->ptr', cur], 56]],
                                ['set!', pick, ['-', pick, 1]]
                            ],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 56]]],
                                ['if', ['==', prev, 0], [store, i64, wp, 8, nxt], [store, i64, ['i64->ptr', prev], 56, nxt]],
                                [store, i64, wp, 152, ['-', [load, i64, wp, 152], 1]],
                                ['if', ['==', [load, i64, wp, 152], 0], ['store-rel', i64, wp, 160, ['+', [load, i64, wp, 160], 1]]],
                                ['if', ['==', [load, i64, wp, 16], cur], [store, i64, wp, 16, prev]],
                                [store, i64, ['i64->ptr', cur], 56, 0],
                                [store, i64, ['i64->ptr', cur], 16, 1],
                                [ret, cur]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_wake_sleeping_peer",
            [[skip_w, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_steal_enabled"]], 0], 0], [ret]],
            [
                'let',
                [[ql, i64, ['load-acq', i64, ['i64->ptr', skip_w], 152]]],
                ['if', ['<=', ql, 0], [ret]],
                [
                    'if',
                    ['and', ['!=', ql, 2], ['or', ['<', ql, 256], ['!=', ['and', ql, 255], 0]]],
                    [
                        progn,
                        [fence],
                        ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0], 0], [ret]]
                    ]
                ]
            ],
            [tailcall, "rt_acr_signal_sleeping_peer", skip_w]
        ],
        [
            routine,
            "rt_acr_wake_sleeping_peer_io",
            [[w, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_steal_enabled"]], 0], 0], [ret]],
            [
                'let',
                [[ql, i64, ['load-acq', i64, ['i64->ptr', w], 152]]],
                ['if', ['<=', ql, 0], [ret]],
                [fence],
                [
                    'if',
                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0], 0],
                    [tailcall, "rt_acr_signal_sleeping_peer", w]
                ],
                ['if', ['<=', ql, 1], [ret]]
            ],
            [
                'let',
                [
                    [ep, i64, ['load-acq', i64, ['i64->ptr', w], 160]],
                    [slot, i64, ['+', [load, i64, ['i64->ptr', w], 48], 124120]]
                ],
                [
                    'if',
                    ['!=', ep, [load, i64, ['i64->ptr', slot], 0]],
                    [progn, [store, i64, ['i64->ptr', slot], 0, ep], [ret]]
                ]
            ],
            [tailcall, "rt_acr_wake_sleeping_peer", w]
        ],
        [
            routine,
            "rt_acr_signal_sleeping_peer",
            [[skip_w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]]],
                ['if', ['<=', nw, 1], [ret]],
                [
                    'let',
                    [[warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]]],
                    ['if', ['==', warr, 0], [ret]],
                    [fence],
                    [
                        'let',
                        [[base_id, i64, [load, i64, ['i64->ptr', skip_w], 72]], [k, i64, 0]],
                        [
                            while,
                            ['<', k, ['-', nw, 1]],
                            [
                                'let*',
                                [
                                    [pid, i64, [urem, ['+', ['+', base_id, 1], k], nw]],
                                    [peer, i64, ['+', warr, ['*', pid, 192]]],
                                    [wk, i64, [call, "rt_acr_claim_worker_wake_ex", peer]]
                                ],
                                ['if', ['!=', wk, 0], [progn, ['call-void', "rt_acr_signal_worker", peer, wk], [ret]]]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_peer_runnext_locked",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]],
                    [warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]],
                    [k, i64, 0]
                ],
                ['if', ['or', ['<=', nw, 1], ['==', warr, 0]], [ret, 0]],
                [
                    while,
                    ['<', k, nw],
                    [
                        'let',
                        [[peer, i64, ['+', warr, ['*', k, 192]]]],
                        [
                            'if',
                            ['!=', peer, w],
                            [
                                progn,
                                ['call-void', "rt_spin_lock", peer],
                                [
                                    'let',
                                    [[rn, i64, ['load-acq', i64, ['i64->ptr', peer], 80]]],
                                    ['call-void', "rt_spin_unlock", peer],
                                    ['if', ['!=', rn, 0], [ret, 1]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', k, ['+', k, 1]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_rn_tag",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                ret,
                [
                    'or',
                    [
                        shl,
                        ['+', [shl, ['load-acq', i64, ['i64->ptr', w], 144], 7], ['load-acq', i64, ['i64->ptr', w], 120]],
                        1
                    ],
                    1
                ]
            ]
        ],
        [
            routine,
            "rt_acr_try_steal",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_steal_enabled"]], 0], 0], [ret, 0]],
            [
                'let',
                [[nw_s, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]]],
                ['if', ['<=', nw_s, 1], [ret, 0]],
                [
                    'let',
                    [
                        [wid, i64, [load, i64, ['i64->ptr', w], 72]],
                        [warr_s, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]],
                        [stc, i64, [load, i64, ['i64->ptr', w], 48]],
                        [seen, i64, 0],
                        [k, i64, 0]
                    ],
                    ['if', ['==', warr_s, 0], [ret, 0]],
                    [
                        while,
                        ['<', k, ['-', nw_s, 1]],
                        [
                            'let*',
                            [
                                [vid, i64, [urem, ['+', ['+', wid, 1], k], nw_s]],
                                [victim, i64, ['+', warr_s, ['*', vid, 192]]],
                                [vlen, i64, ['load-acq', i64, ['i64->ptr', victim], 152]],
                                [vrn_h, i64, ['if', ['>', vlen, 0], 0, ['load-acq', i64, ['i64->ptr', victim], 80]]],
                                [snap, i64, ['+', ['+', stc, 123008], [shl, vid, 4]]],
                                [go, i64, ['if', ['>=', vlen, 256], 1, 0]]
                            ],
                            ['if', ['>', vlen, 0], ['set!', seen, ['or', seen, 1]]],
                            ['if', ['==', ['load-acq', i64, ['i64->ptr', victim], 176], 0], ['set!', seen, ['or', seen, 2]]],
                            [
                                'if',
                                ['and', ['or', ['>', vlen, 0], ['!=', vrn_h, 0]], ['==', go, 0]],
                                [
                                    'let',
                                    [
                                        [
                                            tag,
                                            i64,
                                            [
                                                'if',
                                                ['>', vlen, 0],
                                                [shl, ['load-acq', i64, ['i64->ptr', victim], 160], 1],
                                                [call, "rt_acr_rn_tag", victim]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['!=', tag, [load, i64, ['i64->ptr', snap], 0]],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', snap], 0, tag],
                                            [store, i64, ['i64->ptr', snap], 8, 0],
                                            ['if', ['!=', vrn_h, 0], ['set!', seen, ['or', seen, 2]]]
                                        ],
                                        [
                                            'let',
                                            [[now, i64, [call, "rt_acr_clock_now", stc]], [t0, i64, [load, i64, ['i64->ptr', snap], 8]]],
                                            ['set!', seen, ['or', seen, 1]],
                                            [
                                                'if',
                                                ['==', t0, 0],
                                                [store, i64, ['i64->ptr', snap], 8, ['if', ['==', now, 0], 1, now]],
                                                ['if', ['or', ['<', now, t0], ['>=', ['-', now, t0], 200000]], ['set!', go, 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', go, 0],
                                    [
                                        'or',
                                        ['!=', ['load-acq', i64, ['i64->ptr', victim], 8], 0],
                                        ['!=', ['load-acq', i64, ['i64->ptr', victim], 80], 0]
                                    ],
                                    ['==', ['load-acq', i64, ['i64->ptr', victim], 0], 0]
                                ],
                                [
                                    'let-mv',
                                    [[old_lk, i64], [got_lk, b1]],
                                    [cas, i64, ['i64->ptr', victim], 0, 0, 1],
                                    [
                                        'if',
                                        got_lk,
                                        [
                                            'let*',
                                            [
                                                [cur, i64, 0],
                                                [prev, i64, 0],
                                                [want, i64, [shr, [load, i64, ['i64->ptr', victim], 152], 1]],
                                                [lim, i64, ['if', ['<', want, 1], 1, ['if', ['>', want, 32], 32, want]]],
                                                [got, i64, 0],
                                                [scanned, i64, 0],
                                                [first, i64, 0],
                                                [last, i64, 0]
                                            ],
                                            ['set!', cur, [load, i64, ['i64->ptr', victim], 8]],
                                            [
                                                while,
                                                ['and', ['!=', cur, 0], ['<', got, lim], ['<', scanned, 64]],
                                                [
                                                    'let',
                                                    [[vnxt, i64, [load, i64, ['i64->ptr', cur], 56]]],
                                                    ['set!', scanned, ['+', scanned, 1]],
                                                    [
                                                        'if',
                                                        [
                                                            'and',
                                                            ['==', [load, i64, ['i64->ptr', cur], 16], 0],
                                                            ['==', [load, i64, ['i64->ptr', cur], 144], 0]
                                                        ],
                                                        [
                                                            progn,
                                                            [
                                                                'if',
                                                                ['==', prev, 0],
                                                                [store, i64, ['i64->ptr', victim], 8, vnxt],
                                                                [store, i64, ['i64->ptr', prev], 56, vnxt]
                                                            ],
                                                            ['if', ['==', vnxt, 0], [store, i64, ['i64->ptr', victim], 16, prev]],
                                                            ['store-rel', i64, ['i64->ptr', cur], 8, wid],
                                                            ['if', ['==', first, 0], ['set!', first, cur], [store, i64, ['i64->ptr', last], 56, cur]],
                                                            ['set!', last, cur],
                                                            ['set!', got, ['+', got, 1]]
                                                        ],
                                                        ['set!', prev, cur]
                                                    ],
                                                    ['set!', cur, vnxt]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['>', got, 0],
                                                [
                                                    progn,
                                                    ['call-void', "rt_acr_runq_dec_locked", victim, got],
                                                    [store, i64, ['i64->ptr', last], 56, 0],
                                                    ['call-void', "rt_spin_unlock", victim],
                                                    [xadd, i64, ['i64->ptr', victim], 56, ['-', 0, got]],
                                                    [xadd, i64, ['i64->ptr', w], 56, got],
                                                    [store, i64, ['i64->ptr', snap], 8, 0],
                                                    [store, i64, ['i64->ptr', first], 16, 1],
                                                    [
                                                        'let',
                                                        [[rest, i64, [load, i64, ['i64->ptr', first], 56]]],
                                                        [store, i64, ['i64->ptr', first], 56, 0],
                                                        [
                                                            'if',
                                                            ['!=', rest, 0],
                                                            [
                                                                progn,
                                                                ['call-void', "rt_spin_lock", w],
                                                                [
                                                                    while,
                                                                    ['!=', rest, 0],
                                                                    [
                                                                        'let',
                                                                        [[rn, i64, [load, i64, ['i64->ptr', rest], 56]]],
                                                                        ['call-void', "rt_acr_runq_push_locked", w, rest],
                                                                        ['set!', rest, rn]
                                                                    ]
                                                                ],
                                                                ['call-void', "rt_spin_unlock", w],
                                                                ['call-void', "rt_acr_wake_sleeping_peer", w]
                                                            ]
                                                        ]
                                                    ],
                                                    [ret, first]
                                                ],
                                                [
                                                    'let',
                                                    [[vrn, i64, ['load-acq', i64, ['i64->ptr', victim], 80]]],
                                                    [
                                                        'if',
                                                        [
                                                            'and',
                                                            ['!=', vrn, 0],
                                                            ['==', [load, i64, ['i64->ptr', vrn], 16], 0],
                                                            ['==', [load, i64, ['i64->ptr', vrn], 144], 0],
                                                            ['==', [call, "rt_acr_rn_tag", victim], [load, i64, ['i64->ptr', snap], 0]]
                                                        ],
                                                        [
                                                            'let-mv',
                                                            [['_old_rn', i64], [rn_ok, b1]],
                                                            [cas, i64, ['i64->ptr', victim], 80, vrn, 0],
                                                            [
                                                                'if',
                                                                rn_ok,
                                                                [
                                                                    progn,
                                                                    ['store-rel', i64, ['i64->ptr', vrn], 8, wid],
                                                                    [store, i64, ['i64->ptr', vrn], 56, 0],
                                                                    [store, i64, ['i64->ptr', vrn], 16, 1],
                                                                    ['call-void', "rt_spin_unlock", victim],
                                                                    [xadd, i64, ['i64->ptr', victim], 56, -1],
                                                                    [xadd, i64, ['i64->ptr', w], 56, 1],
                                                                    [store, i64, ['i64->ptr', snap], 8, 0],
                                                                    [ret, vrn]
                                                                ],
                                                                ['call-void', "rt_spin_unlock", victim]
                                                            ]
                                                        ],
                                                        ['call-void', "rt_spin_unlock", victim]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', k, ['+', k, 1]]
                    ],
                    [store, i64, ['i64->ptr', w], 168, seen],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_claim_worker_wake_ex",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[wp, ptr, ['i64->ptr', w]], [sf, i64, ['load-acq', i64, wp, 176]]],
                ['if', ['==', sf, 0], [ret, 0]],
                [
                    'if',
                    ['==', sf, 1],
                    [
                        'let-mv',
                        [['_old', i64], [claimed, b1]],
                        [cas, i64, wp, 176, 1, 0],
                        ['if', claimed, [progn, [xadd, i64, wp, 32, 1], [ret, 1]]]
                    ]
                ],
                [
                    'if',
                    ['==', sf, 2],
                    [
                        'let-mv',
                        [['_old2', i64], [claimed2, b1]],
                        [cas, i64, wp, 176, 2, 0],
                        ['if', claimed2, [progn, [xadd, i64, wp, 32, 1], [ret, 2]]]
                    ]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_claim_worker_wake",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['let', [[k, i64, [call, "rt_acr_claim_worker_wake_ex", w]]], [ret, ['if', ['!=', k, 0], 1, 0]]]
        ],
        [
            routine,
            "rt_acr_reactor_shard_has_waiters",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]]],
                ['if', ['==', shs, 0], [ret, 0]],
                [
                    'let',
                    [
                        [wid, i64, [load, i64, ['i64->ptr', w], 72]],
                        [nsh, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]
                    ],
                    ['if', ['or', ['<', wid, 0], ['>=', wid, nsh]], [ret, 0]],
                    [
                        'let',
                        [[sh, i64, ['+', shs, [shl, wid, 7]]]],
                        [
                            ret,
                            [
                                'if',
                                [
                                    'or',
                                    ['>', ['load-acq', i64, ['i64->ptr', sh], 32], 0],
                                    ['!=', ['load-acq', i64, ['i64->ptr', sh], 48], 0]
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
            routine,
            "rt_acr_reactor_kick_worker",
            [[w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]]],
                ['if', ['==', shs, 0], [ret]],
                [
                    'let',
                    [
                        [wid, i64, [load, i64, ['i64->ptr', w], 72]],
                        [nsh, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]
                    ],
                    ['if', ['or', ['<', wid, 0], ['>=', wid, nsh]], [ret]],
                    [
                        'let',
                        [
                            [evfd, i64, [load, i64, ['i64->ptr', ['+', shs, [shl, wid, 7]]], 16]],
                            [one, i64, ['ptr->i64', [alloca, 8]]]
                        ],
                        [
                            'if',
                            ['>=', evfd, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', one], 0, 1],
                                [
                                    'let',
                                    [[rc, i64, [sys, write, evfd, one, 8]]],
                                    [while, ['==', rc, -4], ['set!', rc, [sys, write, evfd, one, 8]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_signal_worker",
            [[w, i64], [kind, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['==', kind, 1],
                ['sys-void', futex, ['+', w, 32], 129, 1, 0, 0, 0],
                ['if', ['==', kind, 2], ['call-void', "rt_acr_reactor_kick_worker", w]]
            ]
        ],
        [
            routine,
            "rt_acr_wake_local_io",
            [[w, i64], [wid, i64], [act, i64], [waiter, i64], [take, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['call-void', "rt_spin_lock", w],
            [
                'if',
                [
                    'or',
                    ['!=', ['load-acq', i64, ['i64->ptr', act], 8], wid],
                    ['!=', [load, i64, ['i64->ptr', act], 16], 5]
                ],
                [progn, ['call-void', "rt_spin_unlock", w], [ret, 0]]
            ],
            ['store-rel', i64, ['i64->ptr', waiter], 56, 1],
            ['store-rel', i64, ['i64->ptr', act], 216, 1],
            [store, i64, ['i64->ptr', act], 128, 0],
            [store, i64, ['i64->ptr', act], 16, ['if', ['!=', take, 0], 1, 0]],
            ['if', ['==', take, 0], ['call-void', "rt_acr_runq_push_locked", w, act]],
            ['call-void', "rt_spin_unlock", w],
            [ret, ['if', ['!=', take, 0], 2, 1]]
        ],
        [
            routine,
            "rt_acr_wake_batch_on_worker",
            [[w, i64], [wlist, i64], [take_first, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]],
                    [wid, i64, [load, i64, ['i64->ptr', w], 72]],
                    [first_act, i64, 0],
                    [pushed_w, i64, 0],
                    [cur, i64, wlist],
                    [rest_head, i64, 0],
                    [rest_tail, i64, 0]
                ],
                ['call-void', "rt_spin_lock", w],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let*',
                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [act, i64, [load, i64, ['i64->ptr', cur], 40]]],
                        [
                            'if',
                            [
                                'and',
                                ['!=', act, 0],
                                ['==', ['load-acq', i64, ['i64->ptr', act], 8], wid],
                                ['==', [load, i64, ['i64->ptr', act], 16], 5]
                            ],
                            [
                                'let',
                                [[take, i64, ['if', ['and', ['==', first_act, 0], ['!=', take_first, 0]], 1, 0]]],
                                ['store-rel', i64, ['i64->ptr', cur], 56, 1],
                                ['store-rel', i64, ['i64->ptr', act], 216, 1],
                                [store, i64, ['i64->ptr', act], 128, 0],
                                [store, i64, ['i64->ptr', act], 16, take],
                                [
                                    'if',
                                    ['!=', take, 0],
                                    ['set!', first_act, act],
                                    [progn, ['call-void', "rt_acr_runq_push_locked", w, act], ['set!', pushed_w, 1]]
                                ]
                            ],
                            [
                                progn,
                                [store, i64, ['i64->ptr', cur], 0, 0],
                                [
                                    'if',
                                    ['==', rest_tail, 0],
                                    ['set!', rest_head, cur],
                                    [store, i64, ['i64->ptr', rest_tail], 0, cur]
                                ],
                                ['set!', rest_tail, cur]
                            ]
                        ],
                        ['set!', cur, nxt]
                    ]
                ],
                ['call-void', "rt_spin_unlock", w],
                ['set!', cur, rest_head],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let*',
                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [act, i64, [load, i64, ['i64->ptr', cur], 40]]],
                        [
                            'if',
                            ['and', ['!=', act, 0], ['==', ['load-acq', i64, ['i64->ptr', act], 8], wid]],
                            [
                                'let',
                                [
                                    [
                                        local,
                                        i64,
                                        [call, "rt_acr_wake_local_io", w, wid, act, cur, ['if', ['==', first_act, 0], take_first, 0]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', local, 0],
                                    [
                                        progn,
                                        ['if', ['==', local, 2], ['set!', first_act, act], ['set!', pushed_w, 1]],
                                        ['set!', cur, nxt],
                                        [continue]
                                    ]
                                ]
                            ]
                        ],
                        ['if', ['!=', act, 0], [xadd, i64, ['i64->ptr', act], 208, 1]],
                        [store, i64, ['i64->ptr', cur], 0, 0],
                        ['store-rel', i64, ['i64->ptr', cur], 56, 1],
                        [
                            'if',
                            ['!=', act, 0],
                            [
                                'let',
                                [[mlk, i64, ['+', act, 64]]],
                                ['call-void', "rt_spin_lock", mlk],
                                ['store-rel', i64, ['i64->ptr', act], 216, 1],
                                [
                                    'let',
                                    [[widx, i64, ['load-acq', i64, ['i64->ptr', act], 8]]],
                                    [
                                        'if',
                                        ['<', widx, 0],
                                        [progn, ['call-void', "rt_spin_unlock", mlk], ['sys-void', futex, ['+', act, 216], 129, 1, 0, 0, 0]],
                                        [
                                            'let',
                                            [[ow, i64, 0], [taken, i64, 0], [need_wake, i64, 0], [wake_peer, i64, 0]],
                                            [
                                                while,
                                                ['==', 1, 1],
                                                ['set!', ow, ['+', warr, ['*', widx, 192]]],
                                                ['call-void', "rt_spin_lock", ow],
                                                [
                                                    'let',
                                                    [[widx2, i64, ['load-acq', i64, ['i64->ptr', act], 8]]],
                                                    [
                                                        'if',
                                                        ['==', widx2, widx],
                                                        [
                                                            progn,
                                                            [
                                                                'if',
                                                                ['==', [load, i64, ['i64->ptr', act], 16], 5],
                                                                [
                                                                    progn,
                                                                    [store, i64, ['i64->ptr', act], 128, 0],
                                                                    [
                                                                        'if',
                                                                        ['and', ['!=', ow, w], ['==', [load, i64, ['i64->ptr', act], 144], 0]],
                                                                        [
                                                                            progn,
                                                                            ['store-rel', i64, ['i64->ptr', act], 8, wid],
                                                                            [xadd, i64, ['i64->ptr', ow], 56, -1],
                                                                            [xadd, i64, ['i64->ptr', w], 56, 1],
                                                                            ['call-void', "rt_spin_unlock", ow],
                                                                            ['set!', ow, w],
                                                                            ['call-void', "rt_spin_lock", ow]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        'if',
                                                                        ['and', ['==', ow, w], ['!=', take_first, 0], ['==', first_act, 0]],
                                                                        [progn, [store, i64, ['i64->ptr', act], 16, 1], ['set!', first_act, act], ['set!', taken, 1]],
                                                                        [
                                                                            progn,
                                                                            [store, i64, ['i64->ptr', act], 16, 0],
                                                                            ['call-void', "rt_acr_runq_push_locked", ow, act],
                                                                            [
                                                                                'if',
                                                                                ['==', ow, w],
                                                                                ['set!', pushed_w, 1],
                                                                                [
                                                                                    progn,
                                                                                    ['set!', wake_peer, 1],
                                                                                    ['set!', need_wake, [call, "rt_acr_claim_worker_wake_ex", ow]],
                                                                                    [
                                                                                        'if',
                                                                                        [
                                                                                            'and',
                                                                                            ['!=', need_wake, 0],
                                                                                            ['==', [load, i64, ['i64->ptr', ow], 8], [load, i64, ['i64->ptr', ow], 16]]
                                                                                        ],
                                                                                        ['set!', wake_peer, 0]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            ['call-void', "rt_spin_unlock", ow],
                                                            [break]
                                                        ],
                                                        [progn, ['call-void', "rt_spin_unlock", ow], ['set!', widx, widx2], ['if', ['<', widx, 0], [break]]]
                                                    ]
                                                ]
                                            ],
                                            ['call-void', "rt_spin_unlock", mlk],
                                            ['if', ['!=', need_wake, 0], ['call-void', "rt_acr_signal_worker", ow, need_wake]],
                                            ['if', ['!=', wake_peer, 0], ['call-void', "rt_acr_wake_sleeping_peer", ow]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['if', ['!=', act, 0], ['call-void', "rt_acr_desc_release", act]],
                        ['set!', cur, nxt]
                    ]
                ],
                ['if', ['!=', pushed_w, 0], ['call-void', "rt_acr_wake_sleeping_peer_io", w]],
                [ret, first_act]
            ]
        ],
        [
            routine,
            "rt_acr_no_thp_main",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    'linux-kernel',
                    [store, i64, ['i64->ptr', ['+', ['tc-load', base], 123000]], 0, 1],
                    [
                        'if',
                        [
                            'and',
                            ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_opt_sbworker"]], 0], 0],
                            ['!=', ['tc-load', sandbox], 2]
                        ],
                        [
                            'let*',
                            [
                                [ns, i64, ['tc-load', 'nursery-start']],
                                [rb, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]], 0]],
                                [re, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_end"]], 0]],
                                [os, i64, ['tc-load', 'old-start']],
                                [oe, i64, ['tc-load', 'old-end']],
                                [as, i64, ['tc-load', 'old-alt-start']],
                                [ae, i64, ['tc-load', 'old-alt-end']]
                            ],
                            [
                                'if',
                                ['and', ['!=', rb, 0], ['==', rb, ns], ['u>', re, rb]],
                                ['sys-void', madvise, rb, ['-', re, rb], 15]
                            ],
                            [
                                'if',
                                ['!=', ['and', as, 1], 0],
                                [
                                    'let*',
                                    [[sb, i64, ['and', as, -2]], [rr, i64, ['-', ae, sb]]],
                                    ['if', ['and', ['!=', os, 0], ['u>', rr, 0]], ['sys-void', madvise, os, rr, 15]],
                                    ['if', ['and', ['!=', sb, 0], ['u>', rr, 0]], ['sys-void', madvise, sb, rr, 15]]
                                ],
                                ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['sys-void', madvise, os, ['-', oe, os], 15]]
                            ]
                        ]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_acr_ensure_main",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[mp, i64, ['sym-addr', "acr_main_act"]], [cur, i64, ['load-acq', i64, ['i64->ptr', mp], 0]]],
                ['if', ['!=', cur, 0], [ret, cur]],
                [
                    'let',
                    [[lk, i64, ['sym-addr', "acr_main_lock"]]],
                    ['call-void', "rt_spin_lock", lk],
                    ['set!', cur, ['load-acq', i64, ['i64->ptr', mp], 0]],
                    ['if', ['!=', cur, 0], [progn, ['call-void', "rt_spin_unlock", lk], [ret, cur]]],
                    [
                        'let',
                        [[act, i64, [call, "rt_acr_desc_alloc"]]],
                        [
                            'if',
                            ['==', act, 0],
                            [progn, ['call-void', "rt_spin_unlock", lk], ['call-void', "rt_gc_oom"], [ret, 0]]
                        ],
                        [
                            'let',
                            [[ap, ptr, ['i64->ptr', act]]],
                            [store, i64, ap, 0, 1],
                            [store, i64, ap, 8, -1],
                            [store, i64, ap, 16, 7],
                            [store, i64, ap, 32, 0],
                            ['store-rel', i64, ap, 88, 1],
                            [store, val, ap, 104, [nil]]
                        ],
                        [
                            'let',
                            [[tk, i64, ['tc-load', 'thread-kind']]],
                            [
                                'if',
                                ['==', ['and', tk, 4294967295], 0],
                                [
                                    'let',
                                    [[nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]],
                                    ['tc-store', 'thread-kind', ['or', [shl, nid, 32], 1]]
                                ]
                            ]
                        ],
                        ['call-void', "rt_acr_tbl_insert", act],
                        ['store-rel', i64, ['i64->ptr', mp], 0, act],
                        ['call-void', "rt_spin_unlock", lk],
                        ['call-void', "rt_acr_no_thp_main"],
                        [ret, act]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_current_actor",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [act, i64, [load, i64, ['i64->ptr', ['+', tc, 122888]], 0]]],
                ['if', ['!=', act, 0], [ret, act]],
                [
                    'if',
                    [
                        'or',
                        ['!=', [load, i64, ['i64->ptr', ['+', tc, 122896]], 0], 0],
                        [
                            'and',
                            ['!=', ['tc-load', 'thread-kind'], 0],
                            ['!=', ['and', ['tc-load', 'thread-kind'], 4294967295], 1]
                        ]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_not_actor"]], [ret, 0]]
                ],
                [tailcall, "rt_acr_ensure_main"]
            ]
        ]
    ].

%% Return Alien-S v2 routines for message delivery, off-stack reaping, worker scheduling loop,
%% lazy scheduler startup, green-actor entry/catch, and preemption slow path.
% local
xa_acr_rt_sched_routines() ->
    [
        [
            routine,
            "rt_acr_pool_pop",
            [[w, i64], [ssz, i64]],
            '->',
            [i64, i64, i64, i64],
            [attrs, noguard],
            ['call-void', "rt_spin_lock", w],
            [
                'let',
                [[phead, i64, [load, i64, ['i64->ptr', w], 128]]],
                [
                    'if',
                    ['and', ['!=', phead, 0], ['==', [load, i64, ['i64->ptr', ['+', phead, 122960]], 0], ssz]],
                    [
                        'let',
                        [[pcnt, i64, [load, i64, ['i64->ptr', w], 136]]],
                        [store, i64, ['i64->ptr', w], 128, [load, i64, ['i64->ptr', ['+', phead, 122944]], 0]],
                        ['if', ['>', pcnt, 0], [store, i64, ['i64->ptr', w], 136, ['-', pcnt, 1]]],
                        ['call-void', "rt_spin_unlock", w],
                        [
                            ret,
                            phead,
                            [load, i64, ['i64->ptr', ['+', phead, 122952]], 0],
                            [load, i64, ['i64->ptr', ['+', phead, 122968]], 0],
                            [load, i64, ['i64->ptr', ['+', phead, 122976]], 0]
                        ]
                    ]
                ]
            ],
            ['call-void', "rt_spin_unlock", w],
            [ret, 0, 0, 0, 0]
        ],
        [
            routine,
            "rt_acr_init_tc",
            [[act, i64], [w, i64], [ns, i64], [rb, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [tc, i64, [load, i64, ['i64->ptr', act], 32]],
                    [stk, i64, [load, i64, ['i64->ptr', act], 40]],
                    [ssz, i64, [load, i64, ['i64->ptr', act], 48]],
                    [slab_on, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0]],
                    [top, i64, ['if', ['==', slab_on, 0], tc, ['+', ['+', stk, ssz], 2560]]],
                    [tp, ptr, ['i64->ptr', tc]],
                    [nsz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]],
                    [guard_off, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_guard_bytes"]], 0]],
                    [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 63392]], 0, 0],
                [store, i64, tp, 0, tc],
                [store, i64, tp, 8, ['or', [shl, nid, 32], ['and', [load, i64, ['i64->ptr', act], 0], 4294967295]]],
                [store, i64, tp, 16, ns],
                [store, i64, tp, 24, ['+', ns, nsz]],
                [store, i64, tp, 32, nsz],
                [store, i64, tp, 80, nsz],
                [store, i64, tp, 120, rb],
                [store, i64, tp, 136, 512],
                [store, val, tp, 232, [nil]],
                [store, val, tp, 240, [nil]],
                [store, val, tp, 248, [nil]],
                [store, val, tp, 256, [nil]],
                [store, i64, tp, 272, 1],
                [store, i64, tp, 504, ['+', stk, guard_off]],
                [
                    store,
                    i64,
                    ['i64->ptr', ['+', tc, 122880]],
                    0,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slice_budget"]], 0]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 122888]], 0, act],
                [store, i64, ['i64->ptr', ['+', tc, 122896]], 0, w],
                [store, i64, ['i64->ptr', ['+', tc, 122904]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 122912]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 122920]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 122928]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 122936]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 122944]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 122952]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 122960]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 122968]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 122976]], 0, 0],
                [ret, [call, "rt_acr_ctx_init_frame", top, ['sym-addr', "rt_acr_actor_entry"], ns, ['+', ns, nsz]]]
            ]
        ],
        [
            routine,
            "rt_acr_deliver_msg",
            [[act, i64], [payload, i64], [immediate, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[mlk, i64, ['+', act, 64]], [notify, i64, 0], [can_direct, i64, 0]],
                ['if', ['!=', [xchg, i64, ['i64->ptr', mlk], 0, 1], 0], ['call-void', "rt_spin_lock", mlk]],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', act], 88], 0],
                    [progn, ['store-rel', i64, ['i64->ptr', mlk], 0, 0], [ret, 0]]
                ],
                [
                    'let*',
                    [
                        [mlen, i64, [load, i64, ['i64->ptr', act], 168]],
                        [
                            plen,
                            i64,
                            [
                                'if',
                                ['==', ['load-acq', i64, ['i64->ptr', act], 112], 0],
                                ['load-acq', i64, ['i64->ptr', act], 224],
                                0
                            ]
                        ],
                        [mcap, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_max_mbox"]], 0]],
                        [tot, i64, ['+', mlen, plen]]
                    ],
                    [
                        'if',
                        ['>=', ['+', tot, 1], mcap],
                        [
                            'let',
                            [[dlen, i64, 0]],
                            [
                                'if',
                                ['<', tot, mcap],
                                [
                                    'let',
                                    [[btc0, i64, ['load-acq', i64, ['i64->ptr', act], 32]]],
                                    [
                                        'if',
                                        ['and', ['!=', btc0, 0], ['!=', ['load-acq', i64, ['i64->ptr', ['+', btc0, 122960]], 0], 0]],
                                        ['set!', dlen, 1]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['>=', ['+', tot, dlen], mcap],
                                [progn, ['store-rel', i64, ['i64->ptr', mlk], 0, 0], [ret, -1]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['==', immediate, 1],
                            ['==', mlen, 0],
                            ['==', plen, 0],
                            ['>', mcap, 1],
                            ['==', ['load-acq', i64, ['i64->ptr', act], 16], 4],
                            ['==', [load, i64, ['i64->ptr', act], 144], 0],
                            ['!=', [load, i64, ['i64->ptr', act], 128], -2]
                        ],
                        [
                            'let*',
                            [
                                [cur_tc, i64, ['tc-load', base]],
                                [cur_act, i64, [load, i64, ['i64->ptr', ['+', cur_tc, 122888]], 0]],
                                [cur_w, i64, [load, i64, ['i64->ptr', ['+', cur_tc, 122896]], 0]]
                            ],
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', cur_act, 0],
                                    ['!=', cur_w, 0],
                                    ['==', ['load-acq', i64, ['i64->ptr', act], 8], [load, i64, ['i64->ptr', cur_w], 72]],
                                    ['==', [load, i64, ['i64->ptr', cur_w], 80], 0],
                                    ['==', ['load-acq', i64, ['i64->ptr', cur_w], 8], 0],
                                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_seed"]], 0], 0]
                                ],
                                [
                                    'let',
                                    [[btc, i64, [load, i64, ['i64->ptr', act], 32]]],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', btc, 0],
                                            ['!=', [load, i64, ['i64->ptr', act], 24], 0],
                                            ['==', [load, i64, ['i64->ptr', act], 248], 0],
                                            ['==', [load, i64, ['i64->ptr', ['+', btc, 122960]], 0], 0]
                                        ],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', act], 16, 0],
                                            [store, i64, ['i64->ptr', ['+', btc, 122960]], 0, ['xor', payload, 3]],
                                            [
                                                'let',
                                                [[old_rn, i64, [xchg, i64, ['i64->ptr', cur_w], 80, act]]],
                                                [
                                                    'if',
                                                    ['!=', old_rn, 0],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_spin_lock", cur_w],
                                                        ['call-void', "rt_acr_runq_push_locked", cur_w, old_rn],
                                                        ['call-void', "rt_spin_unlock", cur_w]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [
                                                    [
                                                        wake_i,
                                                        i64,
                                                        [
                                                            'if',
                                                            [
                                                                'and',
                                                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_nappers"]], 0], 0],
                                                                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0], 0]
                                                            ],
                                                            1,
                                                            0
                                                        ]
                                                    ]
                                                ],
                                                ['store-rel', i64, ['i64->ptr', mlk], 0, 0],
                                                ['if', ['!=', wake_i, 0], ['call-void', "rt_acr_signal_sleeping_peer", cur_w]],
                                                [ret, 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['==', immediate, 1], ['==', mlen, 0]],
                        [
                            progn,
                            [store, i64, ['i64->ptr', act], 200, ['xor', payload, 3]],
                            ['if', ['and', ['==', plen, 0], ['>', mcap, 1]], ['set!', can_direct, 1]]
                        ],
                        [
                            'let',
                            [[tl, i64, [load, i64, ['i64->ptr', act], 80]], [msg, i64, payload], [append_node, i64, 1]],
                            [
                                'if',
                                ['==', immediate, 1],
                                [
                                    'let',
                                    [
                                        [
                                            wi,
                                            i64,
                                            [
                                                'if',
                                                ['and', ['!=', tl, 0], ['!=', ['and', [load, i64, ['i64->ptr', tl], 16], [shl, 1, 59]], 0]],
                                                [load, i64, ['i64->ptr', tl], 32],
                                                256
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['<', wi, 256],
                                        [
                                            progn,
                                            [storex, i64, ['i64->ptr', tl], wi, 8, 40, payload],
                                            [store, i64, ['i64->ptr', tl], 32, ['+', wi, 1]],
                                            ['set!', append_node, 0]
                                        ],
                                        [
                                            progn,
                                            ['set!', msg, [call, "rt_w2p_msg_alloc", 0]],
                                            ['if', ['==', msg, 0], [progn, ['call-void', "rt_spin_unlock", mlk], [ret, -2]]],
                                            [store, i64, ['i64->ptr', msg], 16, [shl, 1, 59]],
                                            [store, i64, ['i64->ptr', msg], 24, 0],
                                            [store, i64, ['i64->ptr', msg], 32, 1],
                                            [store, i64, ['i64->ptr', msg], 40, payload]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', immediate, 2],
                                    [
                                        'let',
                                        [
                                            [c0, i64, [load, i64, ['i64->ptr', payload], 0]],
                                            [c1, i64, [load, i64, ['i64->ptr', payload], 8]],
                                            [
                                                wi,
                                                i64,
                                                [
                                                    'if',
                                                    ['and', ['!=', tl, 0], ['!=', ['and', [load, i64, ['i64->ptr', tl], 16], [shl, 1, 59]], 0]],
                                                    [load, i64, ['i64->ptr', tl], 32],
                                                    256
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['<=', wi, 253],
                                            [
                                                progn,
                                                [storex, i64, ['i64->ptr', tl], wi, 8, 40, 4],
                                                [storex, i64, ['i64->ptr', tl], ['+', wi, 1], 8, 40, c0],
                                                [storex, i64, ['i64->ptr', tl], ['+', wi, 2], 8, 40, c1],
                                                [store, i64, ['i64->ptr', tl], 32, ['+', wi, 3]],
                                                ['set!', append_node, 0]
                                            ],
                                            [
                                                progn,
                                                ['set!', msg, [call, "rt_w2p_msg_alloc", 0]],
                                                ['if', ['==', msg, 0], [progn, ['call-void', "rt_spin_unlock", mlk], [ret, -2]]],
                                                [store, i64, ['i64->ptr', msg], 16, [shl, 1, 59]],
                                                [store, i64, ['i64->ptr', msg], 24, 0],
                                                [store, i64, ['i64->ptr', msg], 32, 3],
                                                [store, i64, ['i64->ptr', msg], 40, 4],
                                                [store, i64, ['i64->ptr', msg], 48, c0],
                                                [store, i64, ['i64->ptr', msg], 56, c1]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['!=', append_node, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', msg], 0, 0],
                                    [
                                        'if',
                                        ['==', tl, 0],
                                        [store, i64, ['i64->ptr', act], 72, msg],
                                        [store, i64, ['i64->ptr', tl], 0, msg]
                                    ],
                                    [store, i64, ['i64->ptr', act], 80, msg]
                                ]
                            ]
                        ]
                    ],
                    ['set!', notify, ['if', ['==', mlen, 0], 1, 0]],
                    [store, i64, ['i64->ptr', act], 168, ['+', mlen, 1]]
                ],
                [
                    'if',
                    ['<', [load, i64, ['i64->ptr', act], 8], 0],
                    [
                        progn,
                        ['if', ['!=', notify, 0], [xadd, i64, ['i64->ptr', act], 152, 1]],
                        ['call-void', "rt_spin_unlock", mlk],
                        [
                            'if',
                            ['and', ['!=', notify, 0], ['!=', ['load-acq', i64, ['i64->ptr', act], 120], 0]],
                            ['sys-void', futex, ['+', act, 152], 129, 1, 0, 0, 0]
                        ],
                        [ret, 1]
                    ]
                ],
                [
                    'if',
                    ['!=', ['load-acq', i64, ['i64->ptr', act], 16], 4],
                    [progn, ['call-void', "rt_spin_unlock", mlk], [ret, 1]]
                ],
                [
                    'let*',
                    [
                        [widx, i64, ['load-acq', i64, ['i64->ptr', act], 8]],
                        [warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]],
                        [cur_tc, i64, ['tc-load', base]],
                        [cur_act, i64, [load, i64, ['i64->ptr', ['+', cur_tc, 122888]], 0]],
                        [cur_w, i64, [load, i64, ['i64->ptr', ['+', cur_tc, 122896]], 0]],
                        [w, i64, 0],
                        [need_wake, i64, 0],
                        [wake_peer, i64, 0],
                        [wake_idle, i64, 0],
                        [handoff, i64, 0]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['!=', cur_act, 0],
                            ['!=', cur_w, 0],
                            ['==', widx, [load, i64, ['i64->ptr', cur_w], 72]],
                            ['==', [load, i64, ['i64->ptr', act], 144], 0],
                            ['!=', [load, i64, ['i64->ptr', act], 128], -2],
                            ['==', [load, i64, ['i64->ptr', cur_w], 80], 0],
                            ['==', ['load-acq', i64, ['i64->ptr', cur_w], 8], 0],
                            ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_seed"]], 0], 0]
                        ],
                        [
                            progn,
                            [store, i64, ['i64->ptr', act], 16, 0],
                            [
                                'if',
                                ['!=', can_direct, 0],
                                [
                                    'let',
                                    [[btc, i64, [load, i64, ['i64->ptr', act], 32]]],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', btc, 0],
                                            ['!=', [load, i64, ['i64->ptr', act], 24], 0],
                                            ['==', [load, i64, ['i64->ptr', act], 248], 0],
                                            ['==', [load, i64, ['i64->ptr', ['+', btc, 122960]], 0], 0]
                                        ],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', ['+', btc, 122960]], 0, ['xor', payload, 3]],
                                            [store, i64, ['i64->ptr', act], 200, 0],
                                            [store, i64, ['i64->ptr', act], 168, 0]
                                        ]
                                    ]
                                ]
                            ],
                            [store, i64, ['i64->ptr', act], 128, 0],
                            [store, i64, ['i64->ptr', act], 56, 0],
                            [
                                'let',
                                [[old_rn, i64, [xchg, i64, ['i64->ptr', cur_w], 80, act]]],
                                [
                                    'if',
                                    ['!=', old_rn, 0],
                                    [
                                        progn,
                                        ['call-void', "rt_spin_lock", cur_w],
                                        ['call-void', "rt_acr_runq_push_locked", cur_w, old_rn],
                                        ['call-void', "rt_spin_unlock", cur_w]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [
                                    [
                                        wake_i,
                                        i64,
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_nappers"]], 0], 0],
                                                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0], 0]
                                            ],
                                            1,
                                            0
                                        ]
                                    ]
                                ],
                                ['store-rel', i64, ['i64->ptr', mlk], 0, 0],
                                ['if', ['!=', wake_i, 0], ['call-void', "rt_acr_signal_sleeping_peer", cur_w]],
                                [ret, 1]
                            ]
                        ]
                    ],
                    [
                        while,
                        ['==', 1, 1],
                        ['set!', w, ['+', warr, ['*', widx, 192]]],
                        ['call-void', "rt_spin_lock", w],
                        [
                            'let',
                            [[widx2, i64, [load, i64, ['i64->ptr', act], 8]]],
                            [
                                'if',
                                ['==', widx2, widx],
                                [
                                    'let',
                                    [
                                        [
                                            timed,
                                            i64,
                                            [
                                                'if',
                                                [
                                                    'or',
                                                    ['!=', [load, i64, ['i64->ptr', act], 144], 0],
                                                    ['==', [load, i64, ['i64->ptr', act], 128], -2]
                                                ],
                                                1,
                                                0
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['and', ['!=', timed, 0], ['==', [load, i64, ['i64->ptr', act], 16], 4]],
                                        ['call-void', "rt_acr_timer_remove_locked", w, act]
                                    ],
                                    [
                                        'if',
                                        ['==', [load, i64, ['i64->ptr', act], 16], 4],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', act], 16, 0],
                                            [
                                                'if',
                                                ['and', ['!=', can_direct, 0], ['==', timed, 0]],
                                                [
                                                    'let',
                                                    [[btc, i64, [load, i64, ['i64->ptr', act], 32]]],
                                                    [
                                                        'if',
                                                        [
                                                            'and',
                                                            ['!=', btc, 0],
                                                            ['!=', [load, i64, ['i64->ptr', act], 24], 0],
                                                            ['==', [load, i64, ['i64->ptr', act], 248], 0],
                                                            ['==', [load, i64, ['i64->ptr', ['+', btc, 122960]], 0], 0]
                                                        ],
                                                        [
                                                            progn,
                                                            [store, i64, ['i64->ptr', ['+', btc, 122960]], 0, ['xor', payload, 3]],
                                                            [store, i64, ['i64->ptr', act], 200, 0],
                                                            [store, i64, ['i64->ptr', act], 168, 0]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                [
                                                    'and',
                                                    ['!=', cur_act, 0],
                                                    ['!=', cur_w, 0],
                                                    ['==', timed, 0],
                                                    ['==', [load, i64, ['i64->ptr', cur_w], 80], 0],
                                                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_seed"]], 0], 0]
                                                ],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', act], 128, 0],
                                                    [
                                                        'if',
                                                        ['!=', w, cur_w],
                                                        [
                                                            progn,
                                                            ['store-rel', i64, ['i64->ptr', act], 8, [load, i64, ['i64->ptr', cur_w], 72]],
                                                            [xadd, i64, ['i64->ptr', w], 56, -1],
                                                            [xadd, i64, ['i64->ptr', cur_w], 56, 1],
                                                            ['call-void', "rt_spin_unlock", w],
                                                            ['set!', w, cur_w],
                                                            ['call-void', "rt_spin_lock", w]
                                                        ]
                                                    ],
                                                    [store, i64, ['i64->ptr', act], 56, 0],
                                                    [
                                                        'let',
                                                        [[old_next, i64, [xchg, i64, ['i64->ptr', w], 80, act]]],
                                                        ['if', ['!=', old_next, 0], ['call-void', "rt_acr_runq_push_locked", w, old_next]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['!=', [load, i64, ['i64->ptr', w], 8], 0],
                                                        ['set!', wake_peer, 1],
                                                        [
                                                            'if',
                                                            [
                                                                'and',
                                                                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0], 0],
                                                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_nappers"]], 0], 0]
                                                            ],
                                                            ['set!', wake_idle, 1]
                                                        ]
                                                    ],
                                                    ['store-rel', i64, ['i64->ptr', w], 0, 0],
                                                    ['set!', handoff, 1]
                                                ],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', act], 128, 0],
                                                    [
                                                        'let',
                                                        [[nwk, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]]],
                                                        [
                                                            'if',
                                                            ['and', ['==', w, cur_w], ['!=', cur_act, 0], ['>', nwk, 1], ['==', timed, 0]],
                                                            [
                                                                'let*',
                                                                [
                                                                    [cidx, i64, [load, i64, ['i64->ptr', cur_w], 72]],
                                                                    [
                                                                        oidx,
                                                                        i64,
                                                                        [urem, ['+', ['+', cidx, 1], [urem, [load, i64, ['i64->ptr', act], 0], ['-', nwk, 1]]], nwk]
                                                                    ],
                                                                    [ow, i64, ['+', warr, ['*', oidx, 192]]]
                                                                ],
                                                                ['store-rel', i64, ['i64->ptr', act], 8, oidx],
                                                                [xadd, i64, ['i64->ptr', w], 56, -1],
                                                                [xadd, i64, ['i64->ptr', ow], 56, 1],
                                                                ['call-void', "rt_spin_unlock", w],
                                                                ['set!', w, ow],
                                                                ['call-void', "rt_spin_lock", w]
                                                            ]
                                                        ]
                                                    ],
                                                    ['call-void', "rt_acr_runq_push_locked", w, act],
                                                    [
                                                        'if',
                                                        ['!=', [load, i64, ['i64->ptr', w], 8], [load, i64, ['i64->ptr', w], 16]],
                                                        ['set!', wake_peer, 1]
                                                    ],
                                                    ['if', ['!=', w, cur_w], ['set!', need_wake, [call, "rt_acr_claim_worker_wake_ex", w]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['if', ['==', handoff, 0], ['call-void', "rt_spin_unlock", w]],
                                    [break]
                                ],
                                [progn, ['call-void', "rt_spin_unlock", w], ['set!', widx, widx2]]
                            ]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', mlk], 0, 0],
                    ['if', ['!=', need_wake, 0], ['call-void', "rt_acr_signal_worker", w, need_wake]],
                    [
                        'if',
                        ['or', ['!=', wake_peer, 0], ['and', ['==', handoff, 0], ['==', need_wake, 0]]],
                        ['call-void', "rt_acr_wake_sleeping_peer", w]
                    ],
                    ['if', ['!=', wake_idle, 0], ['call-void', "rt_acr_signal_sleeping_peer", w]],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_finish_handoff",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[w, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]]],
                [
                    'if',
                    ['!=', w, 0],
                    [
                        'let',
                        [[prev, i64, [load, i64, ['i64->ptr', w], 96]]],
                        [
                            'if',
                            ['!=', prev, 0],
                            [progn, [store, i64, ['i64->ptr', w], 96, 0], ['store-rel', i64, ['i64->ptr', prev], 64, 0]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_try_recv_handoff",
            [[act, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [tc, i64, ['tc-load', base]],
                    [w, i64, [load, i64, ['i64->ptr', ['+', tc, 122896]], 0]],
                    [mlk, i64, ['+', act, 64]]
                ],
                ['if', ['==', w, 0], [progn, ['call-void', "rt_spin_unlock", mlk], [ret, 0]]],
                [
                    'let',
                    [[streak, i64, [load, i64, ['i64->ptr', w], 120]]],
                    [
                        'if',
                        [
                            'or',
                            ['>=', streak, 64],
                            ['==', ['load-acq', i64, ['i64->ptr', w], 80], 0],
                            ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2],
                            [
                                '>',
                                [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0],
                                [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_cache"]], 0]
                            ]
                        ],
                        [progn, ['store-rel', i64, ['i64->ptr', mlk], 0, 0], [ret, 0]]
                    ],
                    [
                        'let',
                        [[next, i64, [xchg, i64, ['i64->ptr', w], 80, 0]]],
                        ['if', ['==', next, 0], [progn, ['store-rel', i64, ['i64->ptr', mlk], 0, 0], [ret, 0]]],
                        [
                            'if',
                            [
                                'or',
                                ['==', [load, i64, ['i64->ptr', next], 24], 0],
                                ['==', [load, i64, ['i64->ptr', next], 32], 0]
                            ],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', w], 80, next],
                                ['store-rel', i64, ['i64->ptr', mlk], 0, 0],
                                [ret, 0]
                            ]
                        ],
                        [
                            'let',
                            [[ntc, i64, [load, i64, ['i64->ptr', next], 32]]],
                            [store, i64, ['i64->ptr', ['+', ntc, 122896]], 0, w],
                            [store, i64, ['i64->ptr', act], 120, ['+', [load, i64, ['i64->ptr', act], 120], 1]],
                            ['store-rel', i64, ['i64->ptr', act], 16, 4],
                            [store, i64, ['i64->ptr', act], 128, 0],
                            [store, i64, ['i64->ptr', next], 16, 1],
                            [store, i64, ['i64->ptr', ['+', ntc, 122912]], 0, 0],
                            [store, i64, ['i64->ptr', ['+', ntc, 122928]], 0, 0],
                            [
                                'if',
                                ['==', ['load-acq', i64, ['i64->ptr', next], 192], 2],
                                [store, i64, ['i64->ptr', ['+', ntc, 122880]], 0, 0]
                            ],
                            [store, i64, ['i64->ptr', w], 88, next],
                            [store, i64, ['i64->ptr', w], 96, act],
                            [store, i64, ['i64->ptr', w], 120, ['+', streak, 1]],
                            ['call-void', "rt_acr_ctx_switch", ['+', act, 24], [load, i64, ['i64->ptr', next], 24], ntc],
                            [
                                'let',
                                [[w2, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]]],
                                [
                                    'if',
                                    ['!=', w2, 0],
                                    [
                                        'let',
                                        [[prev, i64, [load, i64, ['i64->ptr', w2], 96]]],
                                        [
                                            'if',
                                            ['!=', prev, 0],
                                            [progn, [store, i64, ['i64->ptr', w2], 96, 0], ['store-rel', i64, ['i64->ptr', prev], 64, 0]]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_decode_local_down",
            [[word, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [lid, i64, [shr, word, 4]],
                    [err_bit, i64, ['and', [shr, word, 3], 1]],
                    [p, i64, [call, "rt_alloc", 16]]
                ],
                ['if', ['==', p, 0], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                [store, i64, ['i64->ptr', p], 0, 4168],
                [store, i64, ['i64->ptr', p], 8, lid],
                [
                    'let',
                    [
                        [pid_val, val, ['i64->val', ['or', p, 5]]],
                        [dn_w, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sym_down"]], 0]],
                        [
                            rsn_addr,
                            i64,
                            ['if', ['==', err_bit, 0], ['sym-addr', "acr_sym_normal"], ['sym-addr', "acr_sym_error"]]
                        ],
                        [rsn_w, i64, 0]
                    ],
                    [
                        'if',
                        ['==', dn_w, 0],
                        [
                            progn,
                            ['set!', dn_w, ['val->i64', [call, "rt_b_string_to_symbol", [data, "acr_d_sym_down"]]]],
                            [
                                'if',
                                ['==', ['and', dn_w, 7], 3],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_sym_down"]], 0, dn_w]
                            ]
                        ]
                    ],
                    ['set!', rsn_w, ['load-acq', i64, ['i64->ptr', rsn_addr], 0]],
                    [
                        'if',
                        ['==', rsn_w, 0],
                        [
                            progn,
                            [
                                'set!',
                                rsn_w,
                                [
                                    'val->i64',
                                    [
                                        call,
                                        "rt_b_string_to_symbol",
                                        ['if', ['==', err_bit, 0], [data, "acr_d_sym_normal"], [data, "acr_d_sym_error"]]
                                    ]
                                ]
                            ],
                            ['if', ['==', ['and', rsn_w, 7], 3], ['store-rel', i64, ['i64->ptr', rsn_addr], 0, rsn_w]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [tail1, val, [call, "rt_b_cons", ['i64->val', rsn_w], [nil]]],
                            [tail2, val, [call, "rt_b_cons", pid_val, tail1]]
                        ],
                        [ret, [call, "rt_b_cons", ['i64->val', dn_w], tail2]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_deliver_local_down",
            [[w, i64], [wid, i64], [raw_pid, i64], [is_err, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [cached, i64, [load, i64, ['i64->ptr', w], 104]],
                    [
                        borrowed,
                        b1,
                        [
                            'and',
                            ['!=', cached, 0],
                            ['==', [load, i64, ['i64->ptr', w], 112], wid],
                            ['!=', ['load-acq', i64, ['i64->ptr', cached], 88], 0]
                        ]
                    ],
                    [wact, i64, ['if', borrowed, cached, [call, "rt_acr_tbl_lookup", wid]]]
                ],
                [
                    'if',
                    ['!=', wact, 0],
                    [
                        progn,
                        [
                            'if',
                            ['!=', ['load-acq', i64, ['i64->ptr', wact], 88], 0],
                            [
                                'if',
                                ['==', [shr, raw_pid, 32], 0],
                                [
                                    'let',
                                    [[packed, i64, ['or', [shl, raw_pid, 4], ['or', ['if', ['==', is_err, 0], 0, 8], 2]]]],
                                    [call, "rt_acr_deliver_msg", wact, packed, 1]
                                ],
                                [
                                    'let',
                                    [[enc, i64, [call, "rt_w2p_msg_alloc", 0]]],
                                    [
                                        'if',
                                        ['!=', enc, 0],
                                        [
                                            'let',
                                            [
                                                [p, ptr, ['i64->ptr', ['+', enc, 24]]],
                                                [
                                                    msg,
                                                    i64,
                                                    ['val->i64', ['if', ['==', is_err, 0], [data, "acr_d_down_normal"], [data, "acr_d_down_error"]]]
                                                ]
                                            ],
                                            [memcpy, p, ['i64->ptr', msg], 32],
                                            [store, i64, p, 12, raw_pid],
                                            ['if', ['==', is_err, 0], [store, i8, p, 32, [trunc, i8, 0]]],
                                            [store, i64, ['i64->ptr', enc], 16, ['if', ['==', is_err, 0], 33, 32]],
                                            ['if', ['<=', [call, "rt_acr_deliver_msg", wact, enc, 0], 0], ['call-void', "rt_w2p_msg_free", enc]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['if', ['not', borrowed], ['call-void', "rt_acr_desc_release", wact]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reap_actor",
            [[w, i64], [act, i64], [is_err, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [sb, i64, [load, i64, ['i64->ptr', act], 40]],
                    [ssz, i64, [load, i64, ['i64->ptr', act], 48]],
                    [atc, i64, [load, i64, ['i64->ptr', act], 32]],
                    [saved_ns, i64, ['if', ['!=', atc, 0], [load, i64, ['i64->ptr', ['+', atc, 122968]], 0], 0]],
                    [saved_rb, i64, ['if', ['!=', atc, 0], [load, i64, ['i64->ptr', ['+', atc, 122976]], 0], 0]],
                    [pcap, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_pool_cap"]], 0]],
                    [cur_stk_sz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_stack_bytes"]], 0]],
                    [pooled, i64, 0],
                    [mlk, i64, ['+', act, 64]],
                    [mons, i64, 0],
                    [imon, i64, 0],
                    [mhead, i64, 0],
                    [amsg, i64, 0]
                ],
                [store, i64, ['i64->ptr', act], 24, 0],
                [
                    'let',
                    [[pblk, i64, [load, i64, ['i64->ptr', act], 248]]],
                    [
                        'if',
                        ['!=', pblk, 0],
                        [progn, [store, i64, ['i64->ptr', act], 248, 0], ['call-void', "rt_acr_cblk_free", pblk]]
                    ]
                ],
                ['call-void', "rt_spin_lock", mlk],
                [store, i64, ['i64->ptr', act], 32, 0],
                ['store-rel', i64, ['i64->ptr', act], 88, 0],
                ['set!', mons, [load, i64, ['i64->ptr', act], 96]],
                [store, i64, ['i64->ptr', act], 96, 0],
                ['set!', imon, [load, i64, ['i64->ptr', act], 240]],
                [store, i64, ['i64->ptr', act], 240, 0],
                ['set!', mhead, [load, i64, ['i64->ptr', act], 72]],
                [store, i64, ['i64->ptr', act], 72, 0],
                [store, i64, ['i64->ptr', act], 80, 0],
                [store, i64, ['i64->ptr', act], 168, 0],
                [store, i64, ['i64->ptr', act], 200, 0],
                ['set!', amsg, [load, i64, ['i64->ptr', act], 112]],
                [store, i64, ['i64->ptr', act], 112, 0],
                [store, val, ['i64->ptr', act], 104, [nil]],
                ['call-void', "rt_spin_unlock", mlk],
                [store, i64, ['i64->ptr', act], 40, 0],
                [store, i64, ['i64->ptr', act], 48, 0],
                [
                    'if',
                    ['!=', atc, 0],
                    [
                        'let',
                        [
                            [sc_act, i64, [load, i64, ['i64->ptr', ['+', atc, 122944]], 0]],
                            [sc_lid, i64, [load, i64, ['i64->ptr', ['+', atc, 122952]], 0]]
                        ],
                        [
                            'if',
                            ['!=', sc_act, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', ['+', atc, 122944]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', atc, 122952]], 0, 0],
                                [
                                    'let',
                                    [[old_wc, i64, [load, i64, ['i64->ptr', w], 104]]],
                                    [
                                        'if',
                                        [
                                            'or',
                                            ['==', sc_act, act],
                                            ['==', old_wc, sc_act],
                                            ['==', ['load-acq', i64, ['i64->ptr', sc_act], 88], 0]
                                        ],
                                        ['call-void', "rt_acr_desc_release", sc_act],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', w], 104, sc_act],
                                            [store, i64, ['i64->ptr', w], 112, sc_lid],
                                            ['if', ['!=', old_wc, 0], ['call-void', "rt_acr_desc_release", old_wc]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                ['if', ['!=', atc, 0], ['call-void', "rt_acr_tc_ffi_release", atc]],
                [
                    'if',
                    ['!=', atc, 0],
                    [
                        'let*',
                        [
                            [slab_r, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0]],
                            [cns, i64, ['if', ['==', slab_r, 0], ['+', atc, 123008], ['+', ['+', sb, ssz], 3456]]],
                            [bnsz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]]
                        ],
                        [
                            'if',
                            ['and', ['!=', saved_ns, 0], ['!=', saved_ns, cns]],
                            [progn, ['sys-void', munmap, saved_ns, bnsz], ['set!', saved_ns, 0]]
                        ],
                        [
                            'if',
                            ['and', ['!=', saved_rb, 0], ['!=', saved_rb, ['+', cns, bnsz]]],
                            [progn, ['sys-void', munmap, saved_rb, 4096], ['set!', saved_rb, 0]]
                        ]
                    ]
                ],
                [
                    'if',
                    [
                        'and',
                        ['>', pcap, 0],
                        ['!=', sb, 0],
                        ['!=', atc, 0],
                        ['==', ssz, cur_stk_sz],
                        ['>', ssz, 4096],
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0], 0],
                        ['<', ['load-acq', i64, ['i64->ptr', w], 136], pcap]
                    ],
                    [
                        progn,
                        ['call-void', "rt_acr_scrub_tc", atc],
                        ['call-void', "rt_spin_lock", w],
                        [
                            'let',
                            [[pcnt, i64, [load, i64, ['i64->ptr', w], 136]]],
                            [
                                'if',
                                ['<', pcnt, pcap],
                                [
                                    'let',
                                    [[phead, i64, [load, i64, ['i64->ptr', w], 128]]],
                                    [store, i64, ['i64->ptr', ['+', atc, 122944]], 0, phead],
                                    [store, i64, ['i64->ptr', ['+', atc, 122952]], 0, sb],
                                    [store, i64, ['i64->ptr', ['+', atc, 122960]], 0, ssz],
                                    [store, i64, ['i64->ptr', ['+', atc, 122968]], 0, saved_ns],
                                    [store, i64, ['i64->ptr', ['+', atc, 122976]], 0, saved_rb],
                                    [store, i64, ['i64->ptr', w], 128, atc],
                                    [store, i64, ['i64->ptr', w], 136, ['+', pcnt, 1]],
                                    ['set!', pooled, 1]
                                ]
                            ]
                        ],
                        ['call-void', "rt_spin_unlock", w]
                    ]
                ],
                [
                    'if',
                    [
                        'and',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0], 0],
                        ['!=', atc, 0]
                    ],
                    [
                        'if',
                        ['!=', atc, [load, i64, ['i64->ptr', [load, i64, ['i64->ptr', w], 48]], 124104]],
                        ['call-void', "rt_acr_tc_put", atc]
                    ]
                ],
                [
                    'if',
                    ['==', pooled, 0],
                    ['call-void', "rt_acr_free_actor_region", sb, atc, saved_ns, saved_rb, ssz]
                ],
                ['call-void', "rt_acr_tbl_unlink", act],
                [xadd, i64, ['i64->ptr', w], 56, -1],
                [xadd, i64, ['i64->ptr', ['sym-addr', "acr_live_actors"]], 0, -1],
                ['if', ['u>', amsg, 15], ['call-void', "rt_acr_sarg_free", amsg]],
                [
                    'let',
                    [[cur, i64, mhead]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                            [
                                'if',
                                ['!=', ['and', [load, i64, ['i64->ptr', cur], 16], [shl, 1, 57]], 0],
                                ['call-void', "rt_acr_mv_drop", cur],
                                ['call-void', "rt_w2p_msg_free", cur]
                            ],
                            ['set!', cur, nxt]
                        ]
                    ]
                ],
                [
                    'if',
                    ['!=', ['load-acq', i64, ['i64->ptr', act], 176], 0],
                    ['call-void', "rt_acr_propagate_links", act, is_err]
                ],
                [
                    'let',
                    [[lid_r, i64, ['and', [load, i64, ['i64->ptr', act], 0], 4294967295]]],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_rwatch_cnt"]], 0], 0],
                        ['call-void', "rt_acr_rwatch_on_exit", lid_r, is_err]
                    ],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_rmon_head"]], 0], 0],
                        ['call-void', "rt_acr_rmon_purge_watcher", lid_r]
                    ]
                ],
                [
                    'if',
                    ['or', ['!=', imon, 0], ['!=', mons, 0]],
                    [
                        'let*',
                        [
                            [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                            [lid, i64, ['and', [load, i64, ['i64->ptr', act], 0], 4294967295]],
                            [raw_pid, i64, ['or', [shl, nid, 32], lid]]
                        ],
                        ['if', ['!=', imon, 0], ['call-void', "rt_acr_deliver_local_down", w, imon, raw_pid, is_err]],
                        [
                            'let',
                            [[mc, i64, mons]],
                            [
                                while,
                                ['!=', mc, 0],
                                [
                                    'let',
                                    [[wid, i64, [load, i64, ['i64->ptr', mc], 0]], [nxt, i64, [load, i64, ['i64->ptr', mc], 8]]],
                                    ['call-void', "rt_w2p_mon_free", mc],
                                    ['call-void', "rt_acr_deliver_local_down", w, wid, raw_pid, is_err],
                                    ['set!', mc, nxt]
                                ]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_acr_desc_release", act]
            ]
        ],
        [
            routine,
            "rt_acr_slot_oom",
            [[w, i64], [act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tc, i64, [load, i64, ['i64->ptr', act], 32]]],
                [
                    'if',
                    ['!=', tc, 0],
                    [
                        'let',
                        [[os, i64, [load, i64, ['i64->ptr', tc], 40]], [oe, i64, [load, i64, ['i64->ptr', tc], 48]]],
                        ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
                        ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                        ['call-void', "rt_w2p_fut_drain_dead", tc],
                        ['call-void', "rt_w1s_fut_weak_unmap_tab", tc],
                        ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['sys-void', munmap, os, ['-', oe, os]]],
                        [store, i64, ['i64->ptr', tc], 40, 0],
                        [store, i64, ['i64->ptr', tc], 48, 0],
                        [store, i64, ['i64->ptr', tc], 56, 0]
                    ]
                ],
                ['call-void', "rt_acr_reap_actor", w, act, 1]
            ]
        ],
        [
            routine,
            "rt_acr_worker_entry",
            [[w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [tc, i64, ['tc-load', base]],
                    [ts_i, i64, ['ptr->i64', [alloca, 16]]],
                    [oa_i, i64, ['ptr->i64', [alloca, 8]]],
                    [pdl_i, i64, ['ptr->i64', [alloca, 8]]],
                    [probing, i64, 0],
                    [ran, i64, 0]
                ],
                [store, i64, ['i64->ptr', w], 48, tc],
                [store, i64, ['i64->ptr', ['+', tc, 122888]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 122896]], 0, w],
                ['store-rel', i64, ['i64->ptr', w], 64, 1],
                ['sys-void', futex, ['+', w, 64], 129, 2147483647, 0, 0, 0],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [
                            [act, i64, 0],
                            [min_dl, i64, 0],
                            [pushed_timer, i64, 0],
                            [wake_peer_t, i64, 0],
                            [sim, i64, [load, i64, ['i64->ptr', w], 184]]
                        ],
                        ['call-void', "rt_spin_lock", w],
                        [
                            'let',
                            [[tk, i64, ['+', [load, i64, ['i64->ptr', w], 144], 1]]],
                            [store, i64, ['i64->ptr', w], 144, tk],
                            [
                                'let',
                                [[th, i64, [load, i64, ['i64->ptr', w], 24]], [now, i64, 0]],
                                [
                                    'if',
                                    ['!=', [load, i64, ['i64->ptr', ['+', tc, 126472]], 0], 0],
                                    [
                                        'let',
                                        [
                                            [
                                                all_p,
                                                i64,
                                                [
                                                    'if',
                                                    [
                                                        'or',
                                                        ['==', ['and', tk, 15], 0],
                                                        ['and', ['==', [load, i64, ['i64->ptr', w], 80], 0], ['==', [load, i64, ['i64->ptr', w], 8], 0]]
                                                    ],
                                                    1,
                                                    0
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['or', ['!=', all_p, 0], ['>=', ['-', tk, [load, i64, ['i64->ptr', ['+', tc, 126480]], 0]], 2]],
                                            [
                                                'let-mv',
                                                [[rq, i64], [anow, i64]],
                                                [call, "rt_acr_arm_pending_locked", w, tc, tk, all_p],
                                                ['if', ['!=', rq, 0], ['set!', pushed_timer, 1]],
                                                ['set!', now, anow],
                                                ['set!', th, [load, i64, ['i64->ptr', w], 24]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', th, 0],
                                        ['!=', [load, i64, ['i64->ptr', th], 0], 0],
                                        [
                                            'or',
                                            ['==', ['and', tk, 15], 0],
                                            ['and', ['==', [load, i64, ['i64->ptr', w], 80], 0], ['==', [load, i64, ['i64->ptr', w], 8], 0]]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[fired, i64, 0]],
                                        ['if', ['==', now, 0], ['set!', now, [call, "rt_acr_clock_now", tc]]],
                                        [
                                            while,
                                            [
                                                'and',
                                                ['!=', th, 0],
                                                ['!=', [load, i64, ['i64->ptr', th], 0], 0],
                                                ['<', fired, 1024],
                                                ['or', ['<', now, 0], ['>=', now, [load, i64, ['i64->ptr', th], 16]]]
                                            ],
                                            [
                                                'let',
                                                [[cur, i64, [load, i64, ['i64->ptr', th], 24]], [dl, i64, [load, i64, ['i64->ptr', th], 16]]],
                                                ['call-void', "rt_acr_theap_delete", th, 0],
                                                [store, i64, ['i64->ptr', cur], 136, 0],
                                                [store, i64, ['i64->ptr', cur], 144, 0],
                                                [
                                                    'if',
                                                    [
                                                        'and',
                                                        ['==', [load, i64, ['i64->ptr', cur], 16], 4],
                                                        ['==', [load, i64, ['i64->ptr', cur], 128], dl]
                                                    ],
                                                    [
                                                        'let-mv',
                                                        [['_old_tm', i64], [tm_ok, b1]],
                                                        [cas, i64, ['i64->ptr', cur], 16, 4, 0],
                                                        [
                                                            'if',
                                                            tm_ok,
                                                            [
                                                                progn,
                                                                [store, i64, ['i64->ptr', cur], 128, -1],
                                                                ['call-void', "rt_acr_runq_push_locked", w, cur],
                                                                ['set!', pushed_timer, 1]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                ['call-void', "rt_acr_desc_release", cur],
                                                ['set!', fired, ['+', fired, 1]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['and', ['!=', th, 0], ['!=', [load, i64, ['i64->ptr', th], 0], 0]],
                                            ['set!', min_dl, [load, i64, ['i64->ptr', th], 16]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['!=', sim, 0],
                                [
                                    'if',
                                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_started"]], 0], 0],
                                    ['set!', act, [call, "rt_acr_pop_ready", w]]
                                ],
                                [
                                    'let',
                                    [[streak, i64, [load, i64, ['i64->ptr', w], 120]]],
                                    [store, i64, ['i64->ptr', w], 120, 0],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', [load, i64, ['i64->ptr', w], 8], 0],
                                            ['or', ['!=', pushed_timer, 0], ['>=', streak, 64], ['==', ['and', tk, 15], 0]]
                                        ],
                                        [
                                            'let',
                                            [
                                                [
                                                    rn,
                                                    i64,
                                                    ['if', ['!=', ['load-acq', i64, ['i64->ptr', w], 80], 0], [xchg, i64, ['i64->ptr', w], 80, 0], 0]
                                                ]
                                            ],
                                            ['if', ['!=', rn, 0], ['call-void', "rt_acr_runq_push_locked", w, rn]],
                                            ['set!', act, [load, i64, ['i64->ptr', w], 8]],
                                            [
                                                'let',
                                                [[nxt, i64, [load, i64, ['i64->ptr', act], 56]]],
                                                [store, i64, ['i64->ptr', act], 56, 0],
                                                [store, i64, ['i64->ptr', w], 8, nxt],
                                                ['call-void', "rt_acr_runq_dec_locked", w, 1],
                                                ['if', ['==', nxt, 0], [store, i64, ['i64->ptr', w], 16, 0]],
                                                [store, i64, ['i64->ptr', act], 16, 1]
                                            ],
                                            ['if', ['!=', [load, i64, ['i64->ptr', w], 8], 0], ['set!', wake_peer_t, 1]]
                                        ],
                                        [
                                            progn,
                                            [
                                                'set!',
                                                act,
                                                ['if', ['!=', ['load-acq', i64, ['i64->ptr', w], 80], 0], [xchg, i64, ['i64->ptr', w], 80, 0], 0]
                                            ],
                                            [
                                                'if',
                                                ['!=', act, 0],
                                                [store, i64, ['i64->ptr', act], 16, 1],
                                                [
                                                    progn,
                                                    ['set!', act, [load, i64, ['i64->ptr', w], 8]],
                                                    [
                                                        'if',
                                                        ['!=', act, 0],
                                                        [
                                                            'let',
                                                            [[nxt, i64, [load, i64, ['i64->ptr', act], 56]]],
                                                            [store, i64, ['i64->ptr', act], 56, 0],
                                                            [store, i64, ['i64->ptr', w], 8, nxt],
                                                            ['call-void', "rt_acr_runq_dec_locked", w, 1],
                                                            ['if', ['==', nxt, 0], [store, i64, ['i64->ptr', w], 16, 0]],
                                                            [store, i64, ['i64->ptr', act], 16, 1]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['!=', pushed_timer, 0], ['!=', [load, i64, ['i64->ptr', w], 8], 0]],
                                ['set!', wake_peer_t, 1]
                            ],
                            ['call-void', "rt_spin_unlock", w],
                            ['if', ['!=', wake_peer_t, 0], ['call-void', "rt_acr_wake_sleeping_peer", w]],
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', act, 0],
                                    ['==', sim, 0],
                                    ['==', ['and', tk, 7], 0],
                                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0], 0]
                                ],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['!=', [call, "rt_acr_reactor_shard_has_waiters", w], 0],
                                        ['call-void', "rt_acr_reactor_poll_shard", w, 0, 0, 0, 0]
                                    ],
                                    ['if', ['==', ['and', tk, 63], 0], ['call-void', "rt_acr_reactor_steal_poll_peers", w, 0, 0, 0]]
                                ]
                            ]
                        ],
                        [store, i64, ['i64->ptr', pdl_i], 0, 0],
                        [
                            'if',
                            ['and', ['==', act, 0], ['==', sim, 0]],
                            [
                                progn,
                                [
                                    'if',
                                    ['!=', [call, "rt_acr_reactor_shard_has_waiters", w], 0],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', oa_i], 0, 0],
                                        ['call-void', "rt_acr_reactor_poll_shard", w, 0, 0, 1, oa_i],
                                        ['set!', act, [load, i64, ['i64->ptr', oa_i], 0]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', act, 0],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', oa_i], 0, 0],
                                        ['call-void', "rt_acr_reactor_steal_poll_peers", w, 1, oa_i, pdl_i],
                                        ['set!', act, [load, i64, ['i64->ptr', oa_i], 0]]
                                    ]
                                ]
                            ]
                        ],
                        ['if', ['==', act, 0], ['set!', act, [call, "rt_acr_try_steal", w]]],
                        [
                            'if',
                            [
                                'and',
                                ['==', act, 0],
                                ['!=', ran, 0],
                                ['==', sim, 0],
                                ['==', [call, "rt_acr_reactor_shard_has_waiters", w], 0],
                                ['==', [load, i64, ['i64->ptr', pdl_i], 0], 0]
                            ],
                            [
                                'let',
                                [[sp, i64, 0]],
                                [
                                    while,
                                    ['<', sp, 4096],
                                    [
                                        'if',
                                        [
                                            'or',
                                            ['!=', ['load-acq', i64, ['i64->ptr', w], 80], 0],
                                            ['!=', ['load-acq', i64, ['i64->ptr', w], 8], 0]
                                        ],
                                        [break]
                                    ],
                                    ['spin-hint'],
                                    [
                                        'if',
                                        ['==', ['and', sp, 255], 255],
                                        [progn, ['set!', act, [call, "rt_acr_try_steal", w]], ['if', ['!=', act, 0], [break]]]
                                    ],
                                    ['set!', sp, ['+', sp, 1]]
                                ],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', act, 0],
                                        [
                                            'or',
                                            ['!=', ['load-acq', i64, ['i64->ptr', w], 80], 0],
                                            ['!=', ['load-acq', i64, ['i64->ptr', w], 8], 0]
                                        ]
                                    ],
                                    [continue]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['==', act, 0],
                            [
                                'let*',
                                [
                                    [wseq_s, i64, ['load-acq', i64, ['i64->ptr', w], 32]],
                                    [has_wsh, i64, ['if', ['==', sim, 0], [call, "rt_acr_reactor_shard_has_waiters", w], 0]],
                                    [smode, i64, ['if', ['!=', has_wsh, 0], 2, 1]]
                                ],
                                [
                                    'let*',
                                    [
                                        [tdp, ptr, ['i64->ptr', ['+', [load, i64, ['i64->ptr', w], 48], 124112]]],
                                        [td, i64, [load, i64, tdp, 0]]
                                    ],
                                    [
                                        'if',
                                        ['!=', td, 0],
                                        [progn, [store, i64, tdp, 0, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0, td]]
                                    ]
                                ],
                                [
                                    'let-mv',
                                    [['_sf_old', i64], ['_sf_ok', b1]],
                                    [cas, i64, ['i64->ptr', w], 176, 0, smode],
                                    ['call-void', "rt_spin_lock", w],
                                    [
                                        'let',
                                        [
                                            [local_head, i64, [load, i64, ['i64->ptr', w], 8]],
                                            [local_next, i64, [load, i64, ['i64->ptr', w], 80]]
                                        ],
                                        ['call-void', "rt_spin_unlock", w],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['or', ['!=', local_head, 0], ['!=', local_next, 0]],
                                                [
                                                    'or',
                                                    ['==', sim, 0],
                                                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_started"]], 0], 0]
                                                ]
                                            ],
                                            [progn, ['store-rel', i64, ['i64->ptr', w], 176, 0], [continue]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['and', ['==', smode, 1], ['==', sim, 0], ['!=', [call, "rt_acr_reactor_shard_has_waiters", w], 0]],
                                        [progn, ['store-rel', i64, ['i64->ptr', w], 176, 0], [continue]]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [lg_p, i64, ['+', [load, i64, ['i64->ptr', w], 48], 124080]],
                                            [lg, i64, [load, i64, ['i64->ptr', lg_p], 0]],
                                            [
                                                mw,
                                                i64,
                                                [
                                                    'if',
                                                    [
                                                        'and',
                                                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_steal_enabled"]], 0], 0],
                                                        ['>', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0], 1]
                                                    ],
                                                    1,
                                                    0
                                                ]
                                            ],
                                            [cand, i64, ['if', ['and', ['!=', mw, 0], ['==', lg, 0]], 1, 0]]
                                        ],
                                        [
                                            'if',
                                            ['!=', cand, 0],
                                            [progn, [xadd, i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0, 1], [fence]]
                                        ],
                                        ['set!', act, [call, "rt_acr_try_steal", w]],
                                        [
                                            'if',
                                            ['and', ['==', act, 0], ['==', sim, 0]],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', oa_i], 0, 0],
                                                ['call-void', "rt_acr_reactor_steal_poll_peers", w, 1, oa_i, pdl_i],
                                                ['set!', act, [load, i64, ['i64->ptr', oa_i], 0]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['!=', act, 0],
                                            [
                                                progn,
                                                ['if', ['!=', cand, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0, -1]],
                                                ['store-rel', i64, ['i64->ptr', w], 176, 0]
                                            ],
                                            [
                                                'let*',
                                                [
                                                    [seen, i64, [load, i64, ['i64->ptr', w], 168]],
                                                    [pdl, i64, [load, i64, ['i64->ptr', pdl_i], 0]],
                                                    [
                                                        short,
                                                        i64,
                                                        ['if', ['or', ['!=', ['and', seen, 1], 0], ['and', ['!=', mw, 0], ['==', cand, 0]]], 1, 0]
                                                    ],
                                                    [
                                                        watch,
                                                        i64,
                                                        [
                                                            'if',
                                                            [
                                                                'and',
                                                                ['==', short, 0],
                                                                ['!=', ['and', seen, 2], 0],
                                                                ['!=', cand, 0],
                                                                ['==', ['-', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_nappers"]], 0], probing], 0]
                                                            ],
                                                            1,
                                                            0
                                                        ]
                                                    ]
                                                ],
                                                ['if', ['and', ['>', pdl, 0], ['or', ['==', min_dl, 0], ['<', pdl, min_dl]]], ['set!', min_dl, pdl]],
                                                [
                                                    'if',
                                                    ['and', ['==', short, 0], ['==', watch, 0], ['!=', cand, 0]],
                                                    [
                                                        progn,
                                                        [
                                                            'if',
                                                            ['!=', probing, 0],
                                                            [progn, ['set!', probing, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_idle_nappers"]], 0, -1]]
                                                        ],
                                                        ['if', ['!=', [call, "rt_acr_peer_runnext_locked", w], 0], ['set!', watch, 1]]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['or', ['!=', short, 0], ['!=', watch, 0]],
                                                    [
                                                        'let',
                                                        [[bd, i64, ['+', [call, "rt_acr_clock_now", tc], ['if', ['!=', short, 0], 250000, 2000000]]]],
                                                        [
                                                            'if',
                                                            ['==', probing, 0],
                                                            [progn, ['set!', probing, 1], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_idle_nappers"]], 0, 1]]
                                                        ],
                                                        ['if', ['!=', cand, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0, -1]],
                                                        [
                                                            store,
                                                            i64,
                                                            ['i64->ptr', lg_p],
                                                            0,
                                                            ['if', ['!=', ['and', seen, 1], 0], 4, ['if', ['>', lg, 0], ['-', lg, 1], 0]]
                                                        ],
                                                        ['set!', cand, 0],
                                                        ['if', ['or', ['==', min_dl, 0], ['<', bd, min_dl]], ['set!', min_dl, bd]]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['and', ['==', sim, 0], ['==', ['and', seen, 1], 0], ['==', lg, 0]],
                                                    ['call-void', "rt_acr_slab_reclaim_idle", w, wseq_s, min_dl]
                                                ],
                                                ['set!', ran, 0],
                                                [
                                                    'if',
                                                    ['==', smode, 2],
                                                    [
                                                        progn,
                                                        [store, i64, ['i64->ptr', oa_i], 0, 0],
                                                        ['call-void', "rt_acr_reactor_poll_shard", w, 1, min_dl, 1, oa_i],
                                                        [
                                                            'if',
                                                            ['!=', cand, 0],
                                                            [
                                                                progn,
                                                                [xadd, i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0, -1],
                                                                [store, i64, ['i64->ptr', lg_p], 0, 4]
                                                            ]
                                                        ],
                                                        ['store-rel', i64, ['i64->ptr', w], 176, 0],
                                                        ['set!', act, [load, i64, ['i64->ptr', oa_i], 0]],
                                                        ['if', ['==', act, 0], [continue]]
                                                    ],
                                                    [
                                                        progn,
                                                        [
                                                            'if',
                                                            ['>', min_dl, 0],
                                                            [
                                                                'let*',
                                                                [
                                                                    [sec, i64, [udiv, min_dl, 1000000000]],
                                                                    [nsec, i64, ['-', min_dl, ['*', sec, 1000000000]]],
                                                                    [tsp, ptr, ['i64->ptr', ts_i]]
                                                                ],
                                                                [store, i64, tsp, 0, sec],
                                                                [store, i64, tsp, 8, nsec],
                                                                ['sys-void', futex, ['+', w, 32], 137, wseq_s, ts_i, 0, -1]
                                                            ],
                                                            ['sys-void', futex, ['+', w, 32], 128, wseq_s, 0, 0, 0]
                                                        ],
                                                        [
                                                            'if',
                                                            ['!=', cand, 0],
                                                            [
                                                                progn,
                                                                [xadd, i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0, -1],
                                                                [store, i64, ['i64->ptr', lg_p], 0, 4]
                                                            ]
                                                        ],
                                                        ['store-rel', i64, ['i64->ptr', w], 176, 0],
                                                        [continue]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', ran, 1],
                        [
                            'if',
                            ['!=', probing, 0],
                            [
                                progn,
                                ['set!', probing, 0],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', [xadd, i64, ['i64->ptr', ['sym-addr', "acr_idle_nappers"]], 0, -1], 1],
                                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0], 0],
                                        ['!=', [call, "rt_acr_peer_runnext_locked", w], 0]
                                    ],
                                    ['call-void', "rt_acr_signal_sleeping_peer", w]
                                ]
                            ]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['==', [load, i64, ['i64->ptr', act], 32], 0],
                                ['==', [load, i64, ['i64->ptr', act], 40], 0],
                                ['!=', [load, i64, ['i64->ptr', act], 24], 0],
                                ['!=', [load, i64, ['i64->ptr', act], 248], 0]
                            ],
                            [
                                'if',
                                ['==', [call, "rt_acr_stk_attach", act], 0],
                                [progn, ['call-void', "rt_acr_reap_actor", w, act, 1], [continue]]
                            ]
                        ],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', act], 32], 0],
                            [
                                'let*',
                                [
                                    [started, i64, [load, i64, ['i64->ptr', act], 24]],
                                    [
                                        ntc,
                                        i64,
                                        [
                                            'if',
                                            ['==', started, 0],
                                            [call, "rt_acr_tc_fresh"],
                                            [
                                                'if',
                                                ['==', [load, i64, ['i64->ptr', ['sym-addr', "acr_sim_tc_oom"]], 0], 0],
                                                [call, "rt_acr_tc_alloc"],
                                                0
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', ntc, 0],
                                    [
                                        progn,
                                        ['set!', ntc, [load, i64, ['i64->ptr', [load, i64, ['i64->ptr', w], 48]], 124104]],
                                        ['call-void', "rt_acr_clear_tc", ntc],
                                        [store, i64, ['i64->ptr', ntc], 0, ntc],
                                        [store, val, ['i64->ptr', ntc], 65480, [nil]],
                                        ['store-rel', i64, ['i64->ptr', act], 192, 2]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', started, 0],
                                    [
                                        'call-void',
                                        "rt_acr_tc_snapshot",
                                        ntc,
                                        ['+', ['+', [load, i64, ['i64->ptr', act], 40], [load, i64, ['i64->ptr', act], 48]], 2560],
                                        1
                                    ]
                                ],
                                ['store-rel', i64, ['i64->ptr', act], 32, ntc]
                            ]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['==', [load, i64, ['i64->ptr', act], 24], 0],
                                ['==', [load, i64, ['i64->ptr', act], 40], 0]
                            ],
                            [
                                'let-mv',
                                [[fstk, i64], ['_ftc', i64], ['_fns', i64], ['_frb', i64]],
                                [call, "rt_acr_alloc_actor_region"],
                                ['if', ['==', fstk, 0], [progn, ['call-void', "rt_acr_slot_oom", w, act], [continue]]],
                                [store, i64, ['i64->ptr', act], 40, fstk]
                            ]
                        ],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', act], 24], 0],
                            [
                                'let*',
                                [
                                    [
                                        lns,
                                        i64,
                                        ['+', ['+', [load, i64, ['i64->ptr', act], 40], [load, i64, ['i64->ptr', act], 48]], 3456]
                                    ],
                                    [
                                        srsp,
                                        i64,
                                        [
                                            call,
                                            "rt_acr_init_tc",
                                            act,
                                            w,
                                            lns,
                                            ['+', lns, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]]
                                        ]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', act], 24, srsp]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [atc, i64, [load, i64, ['i64->ptr', act], 32]],
                                [budget, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slice_budget"]], 0]],
                                [
                                    slice,
                                    i64,
                                    [
                                        'if',
                                        ['==', [load, i64, ['i64->ptr', w], 184], 0],
                                        budget,
                                        ['+', 1, [urem, [call, "rt_acr_sim_rand"], budget]]
                                    ]
                                ]
                            ],
                            [store, i64, ['i64->ptr', ['+', atc, 122880]], 0, slice],
                            [store, i64, ['i64->ptr', ['+', atc, 122896]], 0, w],
                            [store, i64, ['i64->ptr', ['+', atc, 122912]], 0, 0],
                            [store, i64, ['i64->ptr', ['+', atc, 122928]], 0, 0],
                            [store, i64, ['i64->ptr', w], 88, act],
                            ['call-void', "rt_acr_ctx_switch", ['+', w, 40], [load, i64, ['i64->ptr', act], 24], atc],
                            [
                                'let',
                                [[hprev, i64, [load, i64, ['i64->ptr', w], 96]]],
                                [
                                    'if',
                                    ['!=', hprev, 0],
                                    [progn, [store, i64, ['i64->ptr', w], 96, 0], ['call-void', "rt_spin_unlock", ['+', hprev, 64]]]
                                ]
                            ],
                            ['set!', act, [load, i64, ['i64->ptr', w], 88]],
                            ['set!', atc, [load, i64, ['i64->ptr', act], 32]],
                            [
                                'let',
                                [[yk, i64, [load, i64, ['i64->ptr', ['+', atc, 122928]], 0]]],
                                [
                                    'if',
                                    ['==', yk, 1],
                                    [
                                        'let',
                                        [[wake_p, i64, 0]],
                                        ['call-void', "rt_spin_lock", w],
                                        [store, i64, ['i64->ptr', act], 16, 0],
                                        ['call-void', "rt_acr_runq_push_locked", w, act],
                                        [
                                            'if',
                                            ['!=', [load, i64, ['i64->ptr', w], 8], [load, i64, ['i64->ptr', w], 16]],
                                            ['set!', wake_p, 1]
                                        ],
                                        ['call-void', "rt_spin_unlock", w],
                                        ['if', ['!=', wake_p, 0], ['call-void', "rt_acr_wake_sleeping_peer", w]]
                                    ],
                                    [
                                        'if',
                                        ['or', ['==', yk, 2], ['==', yk, 6]],
                                        [
                                            'let*',
                                            [
                                                [park_dl, i64, [load, i64, ['i64->ptr', ['+', atc, 122936]], 0]],
                                                [stk_c, i64, [load, i64, ['i64->ptr', act], 40]],
                                                [ssz_c, i64, [load, i64, ['i64->ptr', act], 48]],
                                                [
                                                    detach,
                                                    i64,
                                                    [
                                                        'if',
                                                        [
                                                            'and',
                                                            ['==', yk, 6],
                                                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0], 0],
                                                            ['!=', stk_c, 0]
                                                        ],
                                                        [
                                                            'if',
                                                            [
                                                                'and',
                                                                [
                                                                    '>',
                                                                    [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0],
                                                                    [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_cache"]], 0]
                                                                ],
                                                                ['==', ['load-acq', i64, ['i64->ptr', act], 168], 0],
                                                                ['!=', ['load-acq', i64, ['i64->ptr', act], 192], 2],
                                                                ['!=', [call, "rt_acr_tc_clean", atc], 0]
                                                            ],
                                                            1,
                                                            0
                                                        ],
                                                        0
                                                    ]
                                                ],
                                                [b, i64, ['+', ['+', stk_c, [load, i64, ['i64->ptr', act], 48]], 2560]],
                                                [blk_c, i64, [load, i64, ['i64->ptr', act], 248]],
                                                [sdet, i64, 0]
                                            ],
                                            [
                                                'if',
                                                ['!=', detach, 0],
                                                [
                                                    'let',
                                                    [[sc_act, i64, [load, i64, ['i64->ptr', ['+', atc, 122944]], 0]]],
                                                    [
                                                        'if',
                                                        ['!=', sc_act, 0],
                                                        [
                                                            progn,
                                                            [store, i64, ['i64->ptr', ['+', atc, 122944]], 0, 0],
                                                            [store, i64, ['i64->ptr', ['+', atc, 122952]], 0, 0],
                                                            ['call-void', "rt_acr_desc_release", sc_act]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['and', ['!=', detach, 0], ['!=', blk_c, 0]],
                                                ['set!', sdet, [call, "rt_acr_stk_detach", act, atc, blk_c]]
                                            ],
                                            ['if', ['and', ['!=', detach, 0], ['==', sdet, 0]], ['call-void', "rt_acr_tc_snapshot", atc, b, 0]],
                                            [
                                                'let',
                                                [[mlk, i64, ['+', act, 64]], [wake_p, i64, 0]],
                                                ['call-void', "rt_spin_lock", mlk],
                                                ['if', ['!=', detach, 0], [store, i64, ['i64->ptr', act], 32, 0]],
                                                ['if', ['!=', sdet, 0], [store, i64, ['i64->ptr', act], 40, 0]],
                                                ['call-void', "rt_spin_lock", w],
                                                [
                                                    'if',
                                                    [
                                                        'or',
                                                        ['!=', [load, i64, ['i64->ptr', act], 168], 0],
                                                        ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2]
                                                    ],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_acr_timer_remove_locked", w, act],
                                                        [store, i64, ['i64->ptr', act], 16, 0],
                                                        [store, i64, ['i64->ptr', act], 128, 0],
                                                        ['call-void', "rt_acr_runq_push_locked", w, act],
                                                        [
                                                            'if',
                                                            ['!=', [load, i64, ['i64->ptr', w], 8], [load, i64, ['i64->ptr', w], 16]],
                                                            ['set!', wake_p, 1]
                                                        ]
                                                    ],
                                                    [
                                                        progn,
                                                        [store, i64, ['i64->ptr', act], 120, ['+', [load, i64, ['i64->ptr', act], 120], 1]],
                                                        ['store-rel', i64, ['i64->ptr', act], 16, 4],
                                                        [
                                                            'if',
                                                            ['==', [call, "rt_acr_park_timer_locked", w, act, park_dl], 0],
                                                            [
                                                                progn,
                                                                [store, i64, ['i64->ptr', act], 16, 0],
                                                                [store, i64, ['i64->ptr', act], 128, 0],
                                                                ['call-void', "rt_acr_runq_push_locked", w, act]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                ['call-void', "rt_spin_unlock", w],
                                                ['call-void', "rt_spin_unlock", mlk],
                                                ['if', ['!=', detach, 0], ['call-void', "rt_acr_tc_put", atc]],
                                                [
                                                    'if',
                                                    ['!=', sdet, 0],
                                                    [
                                                        'let',
                                                        [[cn, i64, ['+', b, 896]]],
                                                        [
                                                            'call-void',
                                                            "rt_acr_free_actor_region",
                                                            stk_c,
                                                            0,
                                                            cn,
                                                            ['+', cn, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]],
                                                            ssz_c
                                                        ]
                                                    ]
                                                ],
                                                ['if', ['!=', wake_p, 0], ['call-void', "rt_acr_wake_sleeping_peer", w]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['or', ['==', yk, 3], ['==', yk, 4]],
                                            ['call-void', "rt_acr_reap_actor", w, act, ['if', ['==', yk, 3], 0, 1]],
                                            [
                                                'if',
                                                ['==', yk, 5],
                                                [
                                                    'let',
                                                    [[mlk, i64, ['+', act, 64]], [wake_p, i64, 0]],
                                                    ['call-void', "rt_spin_lock", mlk],
                                                    ['call-void', "rt_spin_lock", w],
                                                    ['call-void', "rt_acr_timer_remove_locked", w, act],
                                                    [
                                                        'if',
                                                        ['!=', ['load-acq', i64, ['i64->ptr', act], 216], 0],
                                                        [
                                                            progn,
                                                            [store, i64, ['i64->ptr', act], 16, 0],
                                                            [store, i64, ['i64->ptr', act], 128, 0],
                                                            ['call-void', "rt_acr_runq_push_locked", w, act],
                                                            [
                                                                'if',
                                                                ['!=', [load, i64, ['i64->ptr', w], 8], [load, i64, ['i64->ptr', w], 16]],
                                                                ['set!', wake_p, 1]
                                                            ]
                                                        ],
                                                        [
                                                            progn,
                                                            [store, i64, ['i64->ptr', act], 16, 5],
                                                            [store, i64, ['i64->ptr', act], 120, ['+', [load, i64, ['i64->ptr', act], 120], 1]],
                                                            [store, i64, ['i64->ptr', act], 128, 0]
                                                        ]
                                                    ],
                                                    ['call-void', "rt_spin_unlock", w],
                                                    ['call-void', "rt_spin_unlock", mlk],
                                                    ['if', ['!=', wake_p, 0], ['call-void', "rt_acr_wake_sleeping_peer", w]]
                                                ],
                                                ['sys-void', exit_group, 125]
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
            routine,
            "rt_acr_sim_release",
            nil,
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_seed"]], 0], 0], [ret]],
            [
                'let',
                [[sw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]]],
                ['if', ['==', sw, 0], [ret]],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_started"]], 0], 0],
                    [progn, ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_sim_started"]], 0, 1], [fence]]
                ],
                [
                    'let',
                    [[wk, i64, [call, "rt_acr_claim_worker_wake_ex", sw]]],
                    ['if', ['!=', wk, 0], ['call-void', "rt_acr_signal_worker", sw, wk]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_park_wait_io",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                while,
                ['==', [xchg, i64, ['i64->ptr', act], 216, 0], 0],
                [
                    'if',
                    ['<', [load, i64, ['i64->ptr', act], 8], 0],
                    [progn, ['call-void', "rt_acr_sim_release"], ['sys-void', futex, ['+', act, 216], 128, 0, 0, 0, 0]],
                    [
                        'let*',
                        [
                            [tc, i64, ['tc-load', base]],
                            [w, i64, [load, i64, ['i64->ptr', ['+', tc, 122896]], 0]],
                            [sched_rsp, i64, [load, i64, ['i64->ptr', w], 40]],
                            [sched_tc, i64, [load, i64, ['i64->ptr', w], 48]]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 122928]], 0, 5],
                        ['call-void', "rt_acr_ctx_switch", ['+', act, 24], sched_rsp, sched_tc],
                        ['call-void', "rt_acr_finish_handoff"]
                    ]
                ]
            ],
            [
                'if',
                [
                    'and',
                    ['>=', [load, i64, ['i64->ptr', act], 8], 0],
                    ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2]
                ],
                [store, i64, ['i64->ptr', ['+', ['tc-load', base], 122880]], 0, 0]
            ]
        ],
        [
            routine,
            "rt_acr_wake_from_io",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[mlk, i64, ['+', act, 64]]],
                ['call-void', "rt_spin_lock", mlk],
                ['store-rel', i64, ['i64->ptr', act], 216, 1],
                [
                    'let',
                    [[widx, i64, ['load-acq', i64, ['i64->ptr', act], 8]]],
                    [
                        'if',
                        ['<', widx, 0],
                        [
                            progn,
                            ['call-void', "rt_spin_unlock", mlk],
                            ['sys-void', futex, ['+', act, 216], 129, 1, 0, 0, 0],
                            [ret]
                        ],
                        [
                            'let',
                            [
                                [warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]],
                                [w, i64, 0],
                                [need_wake, i64, 0],
                                [wake_peer, i64, 0]
                            ],
                            [
                                while,
                                ['==', 1, 1],
                                ['set!', w, ['+', warr, ['*', widx, 192]]],
                                ['call-void', "rt_spin_lock", w],
                                [
                                    'let',
                                    [[widx2, i64, ['load-acq', i64, ['i64->ptr', act], 8]]],
                                    [
                                        'if',
                                        ['==', widx2, widx],
                                        [
                                            progn,
                                            [
                                                'if',
                                                ['==', [load, i64, ['i64->ptr', act], 16], 5],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', act], 16, 0],
                                                    [store, i64, ['i64->ptr', act], 128, 0],
                                                    ['call-void', "rt_acr_runq_push_locked", w, act],
                                                    ['set!', wake_peer, 1],
                                                    ['set!', need_wake, [call, "rt_acr_claim_worker_wake_ex", w]],
                                                    [
                                                        'if',
                                                        [
                                                            'and',
                                                            ['!=', need_wake, 0],
                                                            ['==', [load, i64, ['i64->ptr', w], 8], [load, i64, ['i64->ptr', w], 16]]
                                                        ],
                                                        ['set!', wake_peer, 0]
                                                    ]
                                                ]
                                            ],
                                            ['call-void', "rt_spin_unlock", w],
                                            [break]
                                        ],
                                        [progn, ['call-void', "rt_spin_unlock", w], ['set!', widx, widx2], ['if', ['<', widx, 0], [break]]]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_spin_unlock", mlk],
                            ['if', ['!=', need_wake, 0], ['call-void', "rt_acr_signal_worker", w, need_wake]],
                            ['if', ['!=', wake_peer, 0], ['call-void', "rt_acr_wake_sleeping_peer", w]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_probe_fsgsbase",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', ['arch-id'], 0], [ret, 0]],
            [
                'let',
                [[afd, i64, [sys, openat, -100, ['val->i64', [data, "acr_d_auxv_path"]], 524288, 0]]],
                ['if', ['<', afd, 0], [ret, 0]],
                [
                    'let',
                    [[abuf, ptr, [alloca, 1024]], ['rem', i64, 0], [use_fsgs, i64, 0], [done_aux, i64, 0]],
                    [
                        while,
                        ['==', done_aux, 0],
                        [
                            'let',
                            [[nr, i64, [sys, read, afd, ['+', ['ptr->i64', abuf], 'rem'], ['-', 1024, 'rem']]]],
                            ['if', ['==', nr, -4], [continue]],
                            ['if', ['<=', nr, 0], [break]],
                            [
                                'let',
                                [[tot, i64, ['+', 'rem', nr]], [off, i64, 0]],
                                [
                                    while,
                                    ['<=', ['+', off, 16], tot],
                                    [
                                        'let',
                                        [[at, i64, [load, i64, abuf, off]], [av, i64, [load, i64, abuf, ['+', off, 8]]]],
                                        ['if', ['==', at, 0], [progn, ['set!', done_aux, 1], [break]]],
                                        [
                                            'if',
                                            ['and', ['==', at, 26], ['!=', ['and', av, 2], 0]],
                                            [progn, ['set!', use_fsgs, 1], ['set!', done_aux, 1], [break]]
                                        ]
                                    ],
                                    ['set!', off, ['+', off, 16]]
                                ],
                                [
                                    'if',
                                    ['==', done_aux, 0],
                                    [
                                        'let',
                                        [[new_rem, i64, ['-', tot, off]]],
                                        [
                                            'if',
                                            ['>', off, 0],
                                            [
                                                'let',
                                                [[j, i64, 0]],
                                                [
                                                    while,
                                                    ['<', j, new_rem],
                                                    [store, i8, abuf, j, [load, i8, abuf, ['+', off, j]]],
                                                    ['set!', j, ['+', j, 1]]
                                                ]
                                            ]
                                        ],
                                        ['set!', 'rem', new_rem]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['sys-void', close, afd],
                    [ret, use_fsgs]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_probe_pagesz",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [apple, [ret, 16384]],
                [
                    portable,
                    ['if', ['==', ['arch-id'], 0], [ret, 4096]],
                    [
                        'let',
                        [[afd, i64, [sys, openat, -100, ['val->i64', [data, "acr_d_auxv_path"]], 524288, 0]]],
                        ['if', ['<', afd, 0], [ret, 65536]],
                        [
                            'let',
                            [[abuf, ptr, [alloca, 1024]], [tot, i64, 0], [pg, i64, 0]],
                            [
                                while,
                                ['<', tot, 1024],
                                [
                                    'let',
                                    [[nr, i64, [sys, read, afd, ['+', ['ptr->i64', abuf], tot], ['-', 1024, tot]]]],
                                    ['if', ['==', nr, -4], [continue]],
                                    ['if', ['<=', nr, 0], [break]],
                                    ['set!', tot, ['+', tot, nr]]
                                ]
                            ],
                            ['sys-void', close, afd],
                            [
                                'let',
                                [[off, i64, 0]],
                                [
                                    while,
                                    ['<=', ['+', off, 16], tot],
                                    [
                                        'let',
                                        [[at, i64, [load, i64, abuf, off]]],
                                        ['if', ['==', at, 0], [break]],
                                        ['if', ['==', at, 6], [progn, ['set!', pg, [load, i64, abuf, ['+', off, 8]]], [break]]]
                                    ],
                                    ['set!', off, ['+', off, 16]]
                                ]
                            ],
                            ['if', ['==', pg, 0], [ret, 65536]],
                            ['if', ['or', ['==', pg, 4096], ['==', pg, 16384], ['==', pg, 65536]], [ret, pg]],
                            [ret, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_ensure_sched",
            nil,
            '->',
            nil,
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_inited"]], 0], 0], [ret]],
            ['call-void', "rt_w2p_enter_multicore"],
            [call, "rt_b_string_to_symbol", [data, "acr_d_sym_ok"]],
            [call, "rt_b_string_to_symbol", [data, "acr_d_sym_err"]],
            [call, "rt_b_string_to_symbol", [data, "acr_d_sym_down"]],
            [call, "rt_b_string_to_symbol", [data, "acr_d_sym_normal"]],
            [call, "rt_b_string_to_symbol", [data, "acr_d_sym_error"]],
            [call, "rt_b_string_to_symbol", [data, "acr_d_sym_noproc"]],
            [call, "rt_b_string_to_symbol", [data, "acr_d_sym_exit"]],
            [call, "rt_b_string_to_symbol", [data, "acr_d_sym_kill"]],
            [call, "rt_acr_tbl_ensure"],
            [call, "rt_acr_ensure_main"],
            [
                'let',
                [[slk, i64, ['sym-addr', "acr_sched_lock"]]],
                ['call-void', "rt_spin_lock", slk],
                [
                    'if',
                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_inited"]], 0], 0],
                    [progn, ['call-void', "rt_spin_unlock", slk], [ret]]
                ],
                ['let', [[tfd, i64, [sys, fcntl, 0, 1030, 512]]], ['if', ['>=', tfd, 0], ['sys-void', close, tfd]]],
                [
                    'let*',
                    [
                        [ncpu, i64, [call, "rt_w2p_count_online_cpus"]],
                        [def_w, i64, ['if', ['<=', ncpu, 0], 1, ['if', ['>', ncpu, 4], 4, ncpu]]],
                        [sim_seed, i64, [call, "rt_acr_parse_sim_seed"]],
                        [
                            nw_env,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_workers"]], 18, def_w, 1, 64]
                        ],
                        [nw, i64, ['if', ['!=', sim_seed, 0], 1, nw_env]],
                        [
                            budget,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_budget"]], 17, 2000, 1, 100000000]
                        ],
                        [
                            stk_kb,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_stack_kb"]], 19, 256, 64, 2048]
                        ],
                        [mframe, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_max_frame"]], 0]],
                        [
                            guard_bytes,
                            i64,
                            [
                                'if',
                                ['==', ['arch-id'], 1],
                                ['+', 278528, ['and', ['+', mframe, 16383], -16384]],
                                ['+', 266240, ['and', ['+', mframe, 4095], -4096]]
                            ]
                        ],
                        [
                            stk_bytes,
                            i64,
                            [
                                '+',
                                [
                                    'if',
                                    ['==', ['arch-id'], 1],
                                    ['and', ['+', ['*', stk_kb, 1024], 16383], -16384],
                                    ['and', ['+', ['*', stk_kb, 1024], 4095], -4096]
                                ],
                                guard_bytes
                            ]
                        ],
                        [
                            max_live,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_max_live"]], 19, 100000, 1, 1000000]
                        ],
                        [
                            max_mbox,
                            i64,
                            [
                                call,
                                "rt_acr_parse_env_u64",
                                ['val->i64', [data, "acr_d_env_max_mbox"]],
                                19,
                                1000000,
                                1,
                                100000000
                            ]
                        ],
                        [
                            pool_cap,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_pool_cap"]], 19, 256, 0, 256]
                        ],
                        [
                            steal_env,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_work_steal"]], 21, 1, 0, 1]
                        ],
                        [steal_en, i64, ['if', ['!=', sim_seed, 0], 0, steal_env]],
                        [
                            guard_pg,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_guard_pages"]], 22, 0, 0, 1]
                        ],
                        [
                            slab_en,
                            i64,
                            [
                                'if',
                                ['!=', guard_pg, 0],
                                0,
                                [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_slab"]], 15, 1, 0, 1]
                            ]
                        ],
                        [
                            nur_kb,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_nursery_kb"]], 21, 16, 16, 256]
                        ],
                        [
                            nur_bytes,
                            i64,
                            [
                                'if',
                                ['==', ['arch-id'], 1],
                                ['and', ['+', ['*', nur_kb, 1024], 16383], -16384],
                                ['and', ['+', ['*', nur_kb, 1024], 4095], -4096]
                            ]
                        ],
                        [
                            tc_cache,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_tc_cache"]], 19, 1024, 0, 1000000]
                        ],
                        [
                            fsgs_env,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_fsgsbase"]], 19, 1, 0, 1]
                        ],
                        [use_fsgs, i64, ['if', ['!=', fsgs_env, 0], [call, "rt_acr_probe_fsgsbase"], 0]],
                        [tc_pgsz, i64, [call, "rt_acr_probe_pagesz"]]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_use_fsgsbase"]], 0, use_fsgs],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_tc_pgsz"]], 0, tc_pgsz],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_sim_seed"]], 0, sim_seed],
                    [store, i64, ['i64->ptr', ['sym-addr', "acr_sim_rng"]], 0, sim_seed],
                    [store, i64, ['i64->ptr', ['sym-addr', "acr_sim_started"]], 0, 0],
                    [
                        'if',
                        ['!=', sim_seed, 0],
                        [
                            'let',
                            [
                                [
                                    fail_reattach,
                                    i64,
                                    [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_sim_tc_oom"]], 21, 0, 0, 1]
                                ]
                            ],
                            [store, i64, ['i64->ptr', ['sym-addr', "acr_sim_tc_oom"]], 0, fail_reattach]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0, slab_en],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0, nur_bytes],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_tc_cache"]], 0, tc_cache],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_pool_cap"]], 0, pool_cap],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_steal_enabled"]], 0, steal_en],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0, nw],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_slice_budget"]], 0, budget],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_stack_bytes"]], 0, stk_bytes],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_guard_bytes"]], 0, guard_bytes],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_max_live"]], 0, max_live],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_max_mbox"]], 0, max_mbox],
                    [
                        'let*',
                        [
                            [wbytes, i64, ['and', ['+', ['*', nw, 192], 4095], -4096]],
                            [warr, i64, [sys, mmap, 0, wbytes, 3, 34, -1, 0]]
                        ],
                        [
                            'if',
                            ['or', ['<=', warr, 0], ['u>', warr, -4096]],
                            [
                                progn,
                                ['call-void', "rt_spin_unlock", slk],
                                ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                [ret]
                            ]
                        ],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0, warr],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<', i, nw],
                                [
                                    impl,
                                    [
                                        apple,
                                        [
                                            'let',
                                            [
                                                [w, i64, ['+', warr, ['*', i, 192]]],
                                                [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                                            ],
                                            [
                                                'if',
                                                ['==', tc, 0],
                                                [
                                                    progn,
                                                    ['call-void', "rt_spin_unlock", slk],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                                    [ret]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['!=', slab_en, 0],
                                                [
                                                    'let',
                                                    [[etc, i64, [sys, mmap, 0, 131072, 3, 34, -1, 0]]],
                                                    [
                                                        'if',
                                                        ['or', ['<=', etc, 0], ['u>', etc, -4096]],
                                                        [
                                                            progn,
                                                            ['sys-void', munmap, tc, 131072],
                                                            ['call-void', "rt_spin_unlock", slk],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                                            [ret]
                                                        ]
                                                    ],
                                                    [store, i64, ['i64->ptr', tc], 124104, etc]
                                                ]
                                            ],
                                            [store, i64, ['i64->ptr', w], 72, i],
                                            [store, i64, ['i64->ptr', w], 184, sim_seed],
                                            [store, i64, ['i64->ptr', w], 48, tc],
                                            [store, i64, ['i64->ptr', ['+', tc, 122880]], 0, 1125899906842624],
                                            [store, i64, ['i64->ptr', ['+', tc, 122888]], 0, 0],
                                            [store, i64, ['i64->ptr', ['+', tc, 122896]], 0, w],
                                            [
                                                'if',
                                                ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_worker_entry"], w, tc, tid_out], 0],
                                                [
                                                    progn,
                                                    ['if', ['!=', slab_en, 0], ['sys-void', munmap, [load, i64, ['i64->ptr', tc], 124104], 131072]],
                                                    ['sys-void', munmap, tc, 131072],
                                                    ['call-void', "rt_spin_unlock", slk],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                                    [ret]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        android,
                                        [
                                            'let',
                                            [
                                                [w, i64, ['+', warr, ['*', i, 192]]],
                                                [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                                            ],
                                            [
                                                'if',
                                                ['==', tc, 0],
                                                [
                                                    progn,
                                                    ['call-void', "rt_spin_unlock", slk],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                                    [ret]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['!=', slab_en, 0],
                                                [
                                                    'let',
                                                    [[etc, i64, [sys, mmap, 0, 131072, 3, 34, -1, 0]]],
                                                    [
                                                        'if',
                                                        ['or', ['<=', etc, 0], ['u>', etc, -4096]],
                                                        [
                                                            progn,
                                                            ['sys-void', munmap, tc, 131072],
                                                            ['call-void', "rt_spin_unlock", slk],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                                            [ret]
                                                        ]
                                                    ],
                                                    [store, i64, ['i64->ptr', tc], 124104, etc]
                                                ]
                                            ],
                                            [store, i64, ['i64->ptr', w], 72, i],
                                            [store, i64, ['i64->ptr', w], 184, sim_seed],
                                            [store, i64, ['i64->ptr', w], 48, tc],
                                            [store, i64, ['i64->ptr', ['+', tc, 122880]], 0, 1125899906842624],
                                            [store, i64, ['i64->ptr', ['+', tc, 122888]], 0, 0],
                                            [store, i64, ['i64->ptr', ['+', tc, 122896]], 0, w],
                                            [
                                                'if',
                                                ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_worker_entry"], w, tc, tid_out], 0],
                                                [
                                                    progn,
                                                    ['if', ['!=', slab_en, 0], ['sys-void', munmap, [load, i64, ['i64->ptr', tc], 124104], 131072]],
                                                    ['sys-void', munmap, tc, 131072],
                                                    ['call-void', "rt_spin_unlock", slk],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                                    [ret]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        portable,
                                        [
                                            'let*',
                                            [
                                                [w, i64, ['+', warr, ['*', i, 192]]],
                                                [map_sz, i64, ['if', ['==', slab_en, 0], 2097152, 2228224]],
                                                [stk, i64, [sys, mmap, 0, map_sz, 3, 34, -1, 0]]
                                            ],
                                            [
                                                'if',
                                                ['or', ['<=', stk, 0], ['u>', stk, -4096]],
                                                [
                                                    progn,
                                                    ['call-void', "rt_spin_unlock", slk],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                                    [ret]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['<', [sys, mprotect, stk, 4096, 0], 0],
                                                [
                                                    progn,
                                                    ['sys-void', munmap, stk, map_sz],
                                                    ['call-void', "rt_spin_unlock", slk],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                                    [ret]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [[tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, ['+', stk, 131072], 0, 0, 0]]],
                                                [
                                                    'if',
                                                    ['==', tc, 0],
                                                    [
                                                        progn,
                                                        ['sys-void', munmap, stk, map_sz],
                                                        ['call-void', "rt_spin_unlock", slk],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                                        [ret]
                                                    ]
                                                ],
                                                ['if', ['!=', slab_en, 0], [store, i64, ['i64->ptr', tc], 124104, ['+', stk, 2097152]]],
                                                [store, i64, ['i64->ptr', w], 72, i],
                                                [store, i64, ['i64->ptr', w], 184, sim_seed],
                                                [store, i64, ['i64->ptr', w], 48, tc],
                                                [store, i64, ['i64->ptr', ['+', tc, 122880]], 0, 1125899906842624],
                                                [store, i64, ['i64->ptr', ['+', tc, 122888]], 0, 0],
                                                [store, i64, ['i64->ptr', ['+', tc, 122896]], 0, w],
                                                [
                                                    'let',
                                                    [
                                                        [
                                                            tid,
                                                            i64,
                                                            [call, "rt_clone_thread", ['sym-addr', "rt_acr_worker_entry"], w, ['+', stk, 2097136], tc]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['<', tid, 0],
                                                        [
                                                            progn,
                                                            ['sys-void', munmap, tc, 131072],
                                                            ['sys-void', munmap, stk, map_sz],
                                                            ['call-void', "rt_spin_unlock", slk],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_msg_sched_err"]],
                                                            [ret]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [
                            'let',
                            [[j, i64, 0]],
                            [
                                while,
                                ['<', j, nw],
                                [
                                    'let',
                                    [[w, i64, ['+', warr, ['*', j, 192]]]],
                                    [
                                        while,
                                        ['==', ['load-acq', i64, ['i64->ptr', w], 64], 0],
                                        ['sys-void', futex, ['+', w, 64], 128, 0, 0, 0, 0]
                                    ]
                                ],
                                ['set!', j, ['+', j, 1]]
                            ]
                        ],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_inited"]], 0, 1],
                        ['call-void', "rt_spin_unlock", slk]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reclaim_heap_keep_rb",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_w2p_pool_reset_scratch"],
            ['tc-store', 'is-major', 0],
            [
                'if',
                ['==', [load, i64, ['i64->ptr', ['+', tc, 69632]], 0], 0],
                [
                    'let',
                    [
                        [os, i64, ['tc-load', 'old-start']],
                        [oe, i64, ['tc-load', 'old-end']],
                        [alt_s, i64, ['tc-load', 'old-alt-start']],
                        [alt_e, i64, ['tc-load', 'old-alt-end']],
                        [rb, i64, ['tc-load', 'remset-buf']],
                        [rc, i64, ['tc-load', 'remset-cap']],
                        [ns, i64, ['tc-load', 'nursery-start']]
                    ],
                    ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['sys-void', munmap, os, ['-', oe, os]]],
                    ['tc-store', 'old-start', 0],
                    ['tc-store', 'old-end', 0],
                    ['tc-store', 'old-bump', 0],
                    [
                        'if',
                        ['and', ['!=', alt_s, 0], ['!=', alt_s, os], ['!=', alt_s, ns], ['u>', alt_e, alt_s]],
                        ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]]
                    ],
                    ['tc-store', 'old-alt-start', 0],
                    ['tc-store', 'old-alt-end', 0],
                    ['tc-store', 'remset-count', 0],
                    [
                        'if',
                        ['and', ['!=', rb, 0], ['!=', rc, 512]],
                        [
                            progn,
                            ['if', ['>', rc, 0], ['sys-void', munmap, rb, [shl, rc, 3]]],
                            ['tc-store', 'remset-buf', 0],
                            ['tc-store', 'remset-cap', 0]
                        ]
                    ],
                    ['tc-store', 'semi-size', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_actor_catch",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [sv, i64, [load, i64, ['i64->ptr', ['+', tc, 122920]], 0]]],
                [
                    store,
                    i64,
                    ['i64->ptr', ['+', tc, 122904]],
                    0,
                    ['+', [load, i64, ['i64->ptr', ['+', tc, 122904]], 0], 1]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 63392]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 504]], 0, 0],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['+', tc, 69632]], 0], 0],
                    [progn, ['sys-void', exit_group, 125], [ret]]
                ],
                [
                    'if',
                    ['==', sv, 0],
                    [
                        progn,
                        ['call-void', "rt_write_cstr", 2, [data, "acr_d_err_pfx"]],
                        ['call-void', "rt_write_cstr", 2, msg],
                        ['call-void', "rt_write_cstr", 2, [data, "acr_d_nl"]],
                        ['sys-void', exit_group, 1],
                        [ret]
                    ]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 344]], 0, [load, i64, ['i64->ptr', sv], 0]],
                [store, i64, ['i64->ptr', ['+', tc, 352]], 0, [load, i64, ['i64->ptr', sv], 8]],
                [store, i64, ['i64->ptr', ['+', tc, 360]], 0, [load, i64, ['i64->ptr', sv], 16]],
                [store, i64, ['i64->ptr', ['+', tc, 376]], 0, [load, i64, ['i64->ptr', sv], 24]],
                [store, i64, ['i64->ptr', ['+', tc, 384]], 0, [load, i64, ['i64->ptr', sv], 32]],
                [store, i64, ['i64->ptr', ['+', tc, 392]], 0, [load, i64, ['i64->ptr', sv], 40]],
                ['call-void', "rt_sb_unlock_locks", msg],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[node, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]],
                        ['if', ['==', node, 0], [break]],
                        [store, i64, ['i64->ptr', ['+', tc, 400]], 0, [load, i64, ['i64->ptr', ['+', node, 33554424]], 0]],
                        ['sys-void', munmap, node, 33554432]
                    ]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 280]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 288]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 296]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 304]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 480]], 0, 0],
                [store, i64, ['i64->ptr', ['+', tc, 488]], 0, 0],
                [
                    'let',
                    [[sblim, i64, ['tc-load', 'sb-stack-limit']]],
                    [
                        'if',
                        ['!=', sblim, 0],
                        [progn, ['tc-store', 'sb-stack-limit', 0], ['sys-void', munmap, ['-', sblim, 131072], 16777216]]
                    ]
                ],
                ['call-void', "rt_acr_reclaim_heap_keep_rb", tc],
                ['hp-set', ['tc-load', 'nursery-start']],
                ['hl-set', ['tc-load', 'nursery-end']],
                [store, i64, ['i64->ptr', ['+', tc, 122904]], 0, 0],
                ['call-void', "rt_acr_actor_finish", 1],
                [ret]
            ]
        ],
        [
            routine,
            "rt_acr_apply_list_entry",
            nil,
            '->',
            [val],
            [
                'let*',
                [
                    [tc0, i64, ['tc-load', base]],
                    [act, i64, [load, i64, ['i64->ptr', ['+', tc0, 122888]], 0]],
                    [sv, ptr, [alloca, 48]],
                    [sw0, i64, [load, i64, ['i64->ptr', act], 224]],
                    [sw1, i64, [load, i64, ['i64->ptr', act], 232]]
                ],
                [store, i64, ['i64->ptr', act], 232, 0],
                ['store-rel', i64, ['i64->ptr', act], 224, 0],
                [store, i64, sv, 0, [load, i64, ['i64->ptr', ['+', tc0, 344]], 0]],
                [store, i64, sv, 8, [load, i64, ['i64->ptr', ['+', tc0, 352]], 0]],
                [store, i64, sv, 16, [load, i64, ['i64->ptr', ['+', tc0, 360]], 0]],
                [store, i64, sv, 24, [load, i64, ['i64->ptr', ['+', tc0, 376]], 0]],
                [store, i64, sv, 32, [load, i64, ['i64->ptr', ['+', tc0, 384]], 0]],
                [store, i64, sv, 40, [load, i64, ['i64->ptr', ['+', tc0, 392]], 0]],
                [store, i64, ['i64->ptr', ['+', tc0, 122920]], 0, ['ptr->i64', sv]],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2],
                    [
                        'let',
                        [[kmsg, i64, [load, i64, ['i64->ptr', act], 112]]],
                        [store, val, ['i64->ptr', act], 104, [nil]],
                        ['store-rel', i64, ['i64->ptr', act], 112, 0],
                        ['call-void', "rt_acr_sarg_free", kmsg],
                        ['call-void', "rt_acr_actor_finish", 1]
                    ]
                ],
                [store, i64, ['i64->ptr', ['+', tc0, 63392]], 0, ['sym-addr', "rt_acr_actor_catch"]],
                ['tc-store', sandbox, 0],
                [
                    'let*',
                    [[fn, val, [load, val, ['i64->ptr', act], 104]], [amsg, i64, [load, i64, ['i64->ptr', act], 112]]],
                    [store, val, ['i64->ptr', act], 104, [nil]],
                    [
                        'let',
                        [[args, val, [nil]]],
                        [
                            'if',
                            ['!=', amsg, 0],
                            [
                                'if',
                                ['u<=', amsg, 15],
                                [
                                    'let',
                                    [[w0, i64, sw0], [w1, i64, sw1], [argc, i64, ['and', amsg, 3]], [v0, val, [nil]]],
                                    ['store-rel', i64, ['i64->ptr', act], 112, 0],
                                    [
                                        'if',
                                        ['!=', ['and', amsg, 4], 0],
                                        [
                                            'let',
                                            [[p0, i64, [call, "rt_alloc", 16]]],
                                            [
                                                'if',
                                                ['==', p0, 0],
                                                ['call-void', "rt_gc_oom"],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', p0], 0, 4168],
                                                    [store, i64, ['i64->ptr', p0], 8, w0],
                                                    ['set!', v0, ['i64->val', ['or', p0, 5]]]
                                                ]
                                            ]
                                        ],
                                        ['set!', v0, ['if', ['==', w0, 6], [true], ['i64->val', w0]]]
                                    ],
                                    [
                                        'if',
                                        ['==', argc, 1],
                                        ['set!', args, [call, "rt_b_cons", v0, [nil]]],
                                        [
                                            'let',
                                            [[v1, val, [nil]]],
                                            [
                                                'if',
                                                ['!=', ['and', amsg, 8], 0],
                                                [
                                                    'let',
                                                    [[p1, i64, [call, "rt_alloc", 16]]],
                                                    [
                                                        'if',
                                                        ['==', p1, 0],
                                                        ['call-void', "rt_gc_oom"],
                                                        [
                                                            progn,
                                                            [store, i64, ['i64->ptr', p1], 0, 4168],
                                                            [store, i64, ['i64->ptr', p1], 8, w1],
                                                            ['set!', v1, ['i64->val', ['or', p1, 5]]]
                                                        ]
                                                    ]
                                                ],
                                                ['set!', v1, ['if', ['==', w1, 6], [true], ['i64->val', w1]]]
                                            ],
                                            [
                                                'let',
                                                [[tail1, val, [call, "rt_b_cons", v1, [nil]]]],
                                                ['set!', args, [call, "rt_b_cons", v0, tail1]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let-mv',
                                    [[dec, val], [ok, i64]],
                                    [call, "rt_wire_decode", amsg],
                                    ['store-rel', i64, ['i64->ptr', act], 112, 0],
                                    ['call-void', "rt_acr_sarg_free", amsg],
                                    ['if', ['!=', ok, 0], ['set!', args, dec]]
                                ]
                            ]
                        ],
                        ['let', [['_ign', val, ['call-rt', "rt_apply_list", fn, args]]], [ret, [nil]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_actor_entry",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['call-void', "rt_acr_finish_handoff"],
            [
                'let',
                [['_res', val, [call, "rt_acr_apply_list_entry"]]],
                ['call-void', "rt_acr_actor_finish", 0],
                [ret]
            ]
        ],
        [
            routine,
            "rt_acr_actor_finish",
            [[err_in, i64]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let*',
                [[tc1, i64, ['tc-load', base]], [act, i64, [load, i64, ['i64->ptr', ['+', tc1, 122888]], 0]]],
                [
                    'let',
                    [
                        [
                            is_err,
                            i64,
                            ['if', ['and', ['==', err_in, 0], ['!=', ['load-acq', i64, ['i64->ptr', act], 192], 2]], 0, 1]
                        ],
                        [pbatch, i64, [load, i64, ['i64->ptr', act], 232]]
                    ],
                    [
                        'if',
                        ['!=', pbatch, 0],
                        [
                            progn,
                            ['store-rel', i64, ['i64->ptr', act], 224, 0],
                            [store, i64, ['i64->ptr', act], 232, 0],
                            ['call-void', "rt_w2p_msg_free", pbatch]
                        ]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc1, 63392]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc1, 122920]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc1, 122904]], 0, 1],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let',
                            [[node, i64, [load, i64, ['i64->ptr', ['+', tc1, 400]], 0]]],
                            ['if', ['==', node, 0], [break]],
                            [store, i64, ['i64->ptr', ['+', tc1, 400]], 0, [load, i64, ['i64->ptr', ['+', node, 33554424]], 0]],
                            ['sys-void', munmap, node, 33554432]
                        ]
                    ],
                    [
                        'let',
                        [[sblim, i64, ['tc-load', 'sb-stack-limit']]],
                        [
                            'if',
                            ['!=', sblim, 0],
                            [progn, ['tc-store', 'sb-stack-limit', 0], ['sys-void', munmap, ['-', sblim, 131072], 16777216]]
                        ]
                    ],
                    [
                        'if',
                        ['!=', [load, i64, ['i64->ptr', ['+', tc1, 69648]], 0], 0],
                        ['call-void', "rt_w2p_sbin_release_all", 1],
                        [
                            progn,
                            [
                                'if',
                                ['!=', [load, i64, ['i64->ptr', ['+', tc1, 69704]], 0], 0],
                                [store, i64, ['i64->ptr', ['+', tc1, 69704]], 0, 0]
                            ],
                            [
                                'if',
                                ['!=', [load, i64, ['i64->ptr', ['+', tc1, 69712]], 0], 0],
                                [store, i64, ['i64->ptr', ['+', tc1, 69712]], 0, 0]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['!=', [load, i64, ['i64->ptr', ['+', tc1, 69720]], 0], 0],
                        [
                            progn,
                            ['call-void', "rt_w1s_fut_weak_release_all", tc1, 0],
                            ['call-void', "rt_w2p_fut_drain_dead", tc1],
                            ['call-void', "rt_w1s_fut_weak_unmap_tab", tc1]
                        ]
                    ],
                    [
                        'let',
                        [
                            [ns, i64, ['tc-load', 'nursery-start']],
                            [nsz, i64, ['tc-load', 'nursery-size']],
                            [os, i64, ['tc-load', 'old-start']],
                            [oe, i64, ['tc-load', 'old-end']],
                            [alt_s, i64, ['tc-load', 'old-alt-start']],
                            [alt_e, i64, ['tc-load', 'old-alt-end']],
                            [rb, i64, ['tc-load', 'remset-buf']],
                            [rc, i64, ['tc-load', 'remset-cap']]
                        ],
                        ['hp-set', 0],
                        ['hl-set', 0],
                        ['tc-store', 'nursery-start', 0],
                        ['tc-store', 'nursery-end', 0],
                        ['tc-store', 'nursery-size', 0],
                        ['tc-store', 'old-start', 0],
                        ['tc-store', 'old-end', 0],
                        ['tc-store', 'old-bump', 0],
                        ['tc-store', 'old-alt-start', 0],
                        ['tc-store', 'old-alt-end', 0],
                        ['tc-store', 'remset-buf', 0],
                        ['tc-store', 'remset-count', 0],
                        ['tc-store', 'remset-cap', 0],
                        [
                            'let*',
                            [
                                [base_nsz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]],
                                [stk1, i64, [load, i64, ['i64->ptr', act], 40]],
                                [ssz1, i64, [load, i64, ['i64->ptr', act], 48]],
                                [
                                    slab1,
                                    i64,
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', stk1, 0],
                                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0], 0]
                                        ],
                                        1,
                                        0
                                    ]
                                ],
                                [cns, i64, ['if', ['!=', slab1, 0], ['+', ['+', stk1, ssz1], 3456], ['+', tc1, 123008]]],
                                [keep_ns, i64, ['if', ['==', ns, cns], 1, 0]],
                                [keep_rb, i64, ['if', ['==', rb, ['+', cns, base_nsz]], 1, 0]]
                            ],
                            [
                                'if',
                                ['!=', keep_ns, 0],
                                [store, i64, ['i64->ptr', ['+', tc1, 122968]], 0, ns],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc1, 122968]], 0, 0],
                                    ['if', ['and', ['!=', ns, 0], ['>', nsz, 0]], ['sys-void', munmap, ns, nsz]]
                                ]
                            ],
                            [
                                'if',
                                ['!=', keep_rb, 0],
                                [store, i64, ['i64->ptr', ['+', tc1, 122976]], 0, rb],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc1, 122976]], 0, 0],
                                    ['if', ['and', ['!=', rb, 0], ['>', rc, 0]], ['sys-void', munmap, rb, [shl, rc, 3]]]
                                ]
                            ]
                        ],
                        ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['sys-void', munmap, os, ['-', oe, os]]],
                        [
                            'if',
                            ['and', ['!=', alt_s, 0], ['!=', alt_s, os], ['!=', alt_s, ns], ['u>', alt_e, alt_s]],
                            ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['==', is_err, 0], ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2]],
                        ['set!', is_err, 1]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc1, 122928]], 0, ['if', ['==', is_err, 0], 3, 4]],
                    [
                        'let*',
                        [
                            [w1, i64, [load, i64, ['i64->ptr', ['+', tc1, 122896]], 0]],
                            [sched_rsp, i64, [load, i64, ['i64->ptr', w1], 40]],
                            [sched_tc, i64, [load, i64, ['i64->ptr', w1], 48]]
                        ],
                        ['call-void', "rt_acr_ctx_switch", ['+', act, 24], sched_rsp, sched_tc]
                    ],
                    ['sys-void', exit_group, 124],
                    [ret]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_poll_slow",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [act, i64, [load, i64, ['i64->ptr', ['+', tc, 122888]], 0]]],
                [
                    'if',
                    ['==', act, 0],
                    [progn, [store, i64, ['i64->ptr', ['+', tc, 122880]], 0, 1125899906842624], [ret]]
                ],
                [
                    'if',
                    ['>', [load, i64, ['i64->ptr', ['+', tc, 122904]], 0], 0],
                    [progn, [store, i64, ['i64->ptr', ['+', tc, 122912]], 0, 1], [ret]]
                ],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2],
                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_killed"]], [ret]]
                ],
                [
                    'let*',
                    [
                        [w, i64, [load, i64, ['i64->ptr', ['+', tc, 122896]], 0]],
                        [sched_rsp, i64, [load, i64, ['i64->ptr', w], 40]],
                        [sched_tc, i64, [load, i64, ['i64->ptr', w], 48]]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc, 122912]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 122928]], 0, 1],
                    ['call-void', "rt_acr_ctx_switch", ['+', act, 24], sched_rsp, sched_tc],
                    ['call-void', "rt_acr_finish_handoff"],
                    [ret]
                ]
            ]
        ]
    ].

%% Return Alien-S v2 routines implementing the 7 ACR actor ABI entries and mailbox recv engine.
% local
xa_acr_rt_abi_routines() ->
    [
        [
            routine,
            "rt_acr_park_evac",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [act, i64, [load, i64, ['i64->ptr', ['+', tc, 122888]], 0]]],
                ['if', ['or', ['==', act, 0], ['!=', [load, i64, ['i64->ptr', act], 248], 0]], [ret]],
                ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0], 0], [ret]],
                [
                    'if',
                    [
                        '<=',
                        [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0],
                        [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_cache"]], 0]
                    ],
                    [ret]
                ],
                [
                    'let*',
                    [
                        [stk, i64, [load, i64, ['i64->ptr', act], 40]],
                        [ssz, i64, [load, i64, ['i64->ptr', act], 48]],
                        [top, i64, ['+', ['+', stk, ssz], 2560]],
                        [cns, i64, ['+', top, 896]],
                        [nsz, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]]
                    ],
                    ['if', ['or', ['==', stk, 0], ['==', tc, ['+', stk, ssz]]], [ret]],
                    [
                        'if',
                        [
                            'or',
                            ['!=', ['load-acq', i64, ['i64->ptr', act], 168], 0],
                            ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2]
                        ],
                        [ret]
                    ],
                    ['if', ['==', [call, "rt_acr_tc_clean", tc], 0], [ret]],
                    [
                        'if',
                        [
                            'or',
                            ['!=', [load, i64, ['i64->ptr', tc], 16], cns],
                            ['!=', [load, i64, ['i64->ptr', tc], 24], ['+', cns, nsz]],
                            ['!=', [load, i64, ['i64->ptr', tc], 120], ['+', cns, nsz]],
                            ['!=', [load, i64, ['i64->ptr', tc], 136], 512],
                            ['!=', [load, i64, ['i64->ptr', tc], 64], 0],
                            ['!=', [load, i64, ['i64->ptr', tc], 96], 0],
                            ['!=', [load, i64, ['i64->ptr', tc], 280], 0],
                            ['!=', [load, i64, ['i64->ptr', tc], 480], 0],
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 69648]], 0], 0],
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 69720]], 0], 0]
                        ],
                        [ret]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['!=', [load, i64, ['i64->ptr', tc], 344], 0],
                            ['!=', [load, i64, ['i64->ptr', tc], 352], 0],
                            ['!=', [load, i64, ['i64->ptr', tc], 360], 0],
                            ['!=', [load, i64, ['i64->ptr', tc], 376], 0],
                            ['!=', [load, i64, ['i64->ptr', tc], 384], 0],
                            ['!=', [load, i64, ['i64->ptr', tc], 392], 0]
                        ],
                        [ret]
                    ],
                    [
                        'let',
                        [[sv, i64, [load, i64, ['i64->ptr', ['+', tc, 122920]], 0]]],
                        ['if', ['or', ['u<', sv, stk], ['u>', ['+', sv, 48], top]], [ret]],
                        [
                            'if',
                            [
                                'or',
                                ['!=', [load, i64, ['i64->ptr', sv], 0], 0],
                                ['!=', [load, i64, ['i64->ptr', sv], 8], 0],
                                ['!=', [load, i64, ['i64->ptr', sv], 16], 0],
                                ['!=', [load, i64, ['i64->ptr', sv], 24], 0],
                                ['!=', [load, i64, ['i64->ptr', sv], 32], 0],
                                ['!=', [load, i64, ['i64->ptr', sv], 40], 0]
                            ],
                            [ret]
                        ]
                    ],
                    [
                        'let',
                        [
                            [used, i64, ['-', ['hp-get'], cns]],
                            [fpv, i64, ['fp-get']],
                            [os, i64, [load, i64, ['i64->ptr', tc], 40]]
                        ],
                        ['if', ['or', ['<', used, 0], ['>', used, nsz], ['u<=', fpv, stk], ['u>=', fpv, top]], [ret]],
                        [
                            'if',
                            ['==', os, 0],
                            [
                                'if',
                                [
                                    'or',
                                    ['>', used, 1024],
                                    ['!=', [load, i64, ['i64->ptr', tc], 104], 0],
                                    ['!=', [load, i64, ['i64->ptr', tc], 112], 0],
                                    ['!=', [load, i64, ['i64->ptr', tc], 128], 0]
                                ],
                                [ret]
                            ],
                            [
                                'if',
                                ['u>', ['+', [load, i64, ['i64->ptr', tc], 56], used], [load, i64, ['i64->ptr', tc], 48]],
                                [ret]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [himg, i64, ['if', ['==', os, 0], used, 0]],
                                [
                                    need,
                                    i64,
                                    [
                                        '+',
                                        ['+', ['+', 64, himg], ['+', 32, [shl, [call, "rt_acr_snap_nnz", tc], 3]]],
                                        ['+', ['-', top, fpv], 256]
                                    ]
                                ],
                                [cls, i64, [shr, ['-', need, 1], 6]]
                            ],
                            ['if', ['>', cls, 31], [ret]],
                            [
                                'let',
                                [[blk, i64, [call, "rt_acr_cblk_alloc", cls]]],
                                ['if', ['==', blk, 0], [ret]],
                                [store, i64, ['i64->ptr', blk], 0, cls],
                                [store, i64, ['i64->ptr', blk], 24, 0],
                                [
                                    'let',
                                    [[hlen, i64, 0], [remcnt, i64, [load, i64, ['i64->ptr', tc], 128]]],
                                    [
                                        'if',
                                        ['or', ['>', used, 0], ['!=', remcnt, 0]],
                                        [
                                            'if',
                                            ['!=', os, 0],
                                            ['call-void', "rt_gc_entry"],
                                            [
                                                'let',
                                                [
                                                    [g0, i64, [load, i64, ['i64->ptr', tc], 144]],
                                                    [g1, i64, [load, i64, ['i64->ptr', tc], 152]],
                                                    [g2, i64, [load, i64, ['i64->ptr', tc], 160]],
                                                    [g3, i64, [load, i64, ['i64->ptr', tc], 168]]
                                                ],
                                                [store, i64, ['i64->ptr', tc], 40, ['+', blk, 64]],
                                                [store, i64, ['i64->ptr', tc], 56, ['+', blk, 64]],
                                                [store, i64, ['i64->ptr', tc], 48, ['+', ['+', blk, 64], used]],
                                                ['call-void', "rt_gc_entry"],
                                                ['set!', hlen, ['-', [load, i64, ['i64->ptr', tc], 56], ['+', blk, 64]]],
                                                [store, i64, ['i64->ptr', tc], 40, 0],
                                                [store, i64, ['i64->ptr', tc], 48, 0],
                                                [store, i64, ['i64->ptr', tc], 56, 0],
                                                [store, i64, ['i64->ptr', tc], 144, g0],
                                                [store, i64, ['i64->ptr', tc], 152, g1],
                                                [store, i64, ['i64->ptr', tc], 160, g2],
                                                [store, i64, ['i64->ptr', tc], 168, g3]
                                            ]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', blk], 16, hlen],
                                    [
                                        'if',
                                        ['or', ['!=', ['hp-get'], cns], ['!=', [load, i64, ['i64->ptr', tc], 128], 0]],
                                        [store, i64, ['i64->ptr', blk], 24, 2]
                                    ],
                                    [store, i64, ['i64->ptr', act], 248, blk]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_park_restore",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [act, i64, [load, i64, ['i64->ptr', ['+', tc, 122888]], 0]]],
                ['if', ['==', act, 0], [ret]],
                [
                    'let',
                    [[blk, i64, [load, i64, ['i64->ptr', act], 248]]],
                    ['if', ['==', blk, 0], [ret]],
                    [
                        'let',
                        [
                            [hlen, i64, [load, i64, ['i64->ptr', blk], 16]],
                            [fl, i64, [load, i64, ['i64->ptr', blk], 24]],
                            [ns, i64, [load, i64, ['i64->ptr', tc], 16]],
                            [ne, i64, [load, i64, ['i64->ptr', tc], 24]],
                            [nb, i64, [load, i64, ['i64->ptr', tc], 16]]
                        ],
                        [
                            'if',
                            ['>', hlen, 0],
                            [
                                'let',
                                [
                                    [g0, i64, [load, i64, ['i64->ptr', tc], 144]],
                                    [g1, i64, [load, i64, ['i64->ptr', tc], 152]],
                                    [g2, i64, [load, i64, ['i64->ptr', tc], 160]],
                                    [g3, i64, [load, i64, ['i64->ptr', tc], 168]],
                                    [nsz0, i64, [load, i64, ['i64->ptr', tc], 32]],
                                    [hb, i64, ['+', blk, 64]]
                                ],
                                [store, i64, ['i64->ptr', tc], 40, ns],
                                [store, i64, ['i64->ptr', tc], 56, ns],
                                [store, i64, ['i64->ptr', tc], 48, ne],
                                [store, i64, ['i64->ptr', tc], 16, hb],
                                [store, i64, ['i64->ptr', tc], 24, ['+', hb, hlen]],
                                [store, i64, ['i64->ptr', tc], 32, hlen],
                                ['hp-set', ['+', hb, hlen]],
                                ['hl-set', ['+', hb, hlen]],
                                ['call-void', "rt_gc_entry"],
                                ['set!', nb, [load, i64, ['i64->ptr', tc], 56]],
                                [store, i64, ['i64->ptr', tc], 16, ns],
                                [store, i64, ['i64->ptr', tc], 24, ne],
                                [store, i64, ['i64->ptr', tc], 32, nsz0],
                                [store, i64, ['i64->ptr', tc], 40, 0],
                                [store, i64, ['i64->ptr', tc], 48, 0],
                                [store, i64, ['i64->ptr', tc], 56, 0],
                                [store, i64, ['i64->ptr', tc], 144, g0],
                                [store, i64, ['i64->ptr', tc], 152, g1],
                                [store, i64, ['i64->ptr', tc], 160, g2],
                                [store, i64, ['i64->ptr', tc], 168, g3]
                            ]
                        ],
                        ['if', ['or', ['>', hlen, 0], ['==', ['and', fl, 2], 0]], [progn, ['hp-set', nb], ['hl-set', ne]]],
                        [store, i64, ['i64->ptr', act], 248, 0],
                        ['call-void', "rt_acr_cblk_free", blk]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_clock_now",
            [[stc, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[now, i64, [call, "rt_w1s_now_ns"]]],
                [
                    'if',
                    ['>', now, [load, i64, ['i64->ptr', ['+', stc, 126464]], 0]],
                    [store, i64, ['i64->ptr', ['+', stc, 126464]], 0, now]
                ],
                [ret, now]
            ]
        ],
        [
            routine,
            "rt_acr_dl_after",
            [[now, i64], [rel_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', now, 0], [ret, 1]],
            ['if', ['>', rel_ns, ['-', 9223372036854775807, now]], [ret, 9223372036854775807]],
            [ret, ['+', now, rel_ns]]
        ],
        [
            routine,
            "rt_acr_park_timer_locked",
            [[w, i64], [act, i64], [park_dl, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['>', park_dl, 0],
                [
                    progn,
                    [store, i64, ['i64->ptr', act], 128, park_dl],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', act], 144], 0],
                        [ret, [call, "rt_acr_timer_insert_locked", w, act, park_dl]]
                    ],
                    ['call-void', "rt_acr_timer_update_locked", w, act, park_dl],
                    [ret, 1]
                ]
            ],
            ['call-void', "rt_acr_timer_remove_locked", w, act],
            [store, i64, ['i64->ptr', act], 128, 0],
            ['if', ['>', park_dl, -2], [ret, 1]],
            [
                'let*',
                [
                    [stc, i64, [load, i64, ['i64->ptr', w], 48]],
                    [n, i64, [load, i64, ['i64->ptr', ['+', stc, 126472]], 0]],
                    [rel, i64, ['-', -2, park_dl]],
                    [tk, i64, [load, i64, ['i64->ptr', w], 144]]
                ],
                [
                    'if',
                    ['>=', n, 32],
                    [
                        'let',
                        [[dl, i64, [call, "rt_acr_dl_after", [call, "rt_acr_clock_now", stc], rel]]],
                        [store, i64, ['i64->ptr', act], 128, dl],
                        [ret, [call, "rt_acr_timer_insert_locked", w, act, dl]]
                    ]
                ],
                [
                    'let',
                    [[e, i64, ['+', ['+', stc, 126488], [shl, n, 5]]]],
                    [store, i64, ['i64->ptr', act], 128, -2],
                    ['if', ['==', n, 0], [store, i64, ['i64->ptr', ['+', stc, 126480]], 0, tk]],
                    [store, i64, ['i64->ptr', e], 0, act],
                    [store, i64, ['i64->ptr', e], 8, [call, "rt_acr_park_key", act]],
                    [store, i64, ['i64->ptr', e], 16, rel],
                    [store, i64, ['i64->ptr', e], 24, tk],
                    [store, i64, ['i64->ptr', ['+', stc, 126472]], 0, ['+', n, 1]],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_park_key",
            [[act, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                ret,
                [
                    'or',
                    [shl, [load, i64, ['i64->ptr', act], 0], 32],
                    ['and', [load, i64, ['i64->ptr', act], 120], 4294967295]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_arm_pending_locked",
            [[w, i64], [stc, i64], [tk, i64], [all_p, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [
                    [n, i64, [load, i64, ['i64->ptr', ['+', stc, 126472]], 0]],
                    [i, i64, 0],
                    [kept, i64, 0],
                    [now, i64, 0],
                    [requeued, i64, 0]
                ],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [[e, i64, ['+', ['+', stc, 126488], [shl, i, 5]]], [act, i64, [load, i64, ['i64->ptr', e], 0]]],
                        [
                            'if',
                            [
                                'and',
                                ['==', ['load-acq', i64, ['i64->ptr', act], 16], 4],
                                ['==', [call, "rt_acr_park_key", act], [load, i64, ['i64->ptr', e], 8]],
                                ['==', [load, i64, ['i64->ptr', act], 8], [load, i64, ['i64->ptr', w], 72]],
                                ['==', [load, i64, ['i64->ptr', act], 128], -2],
                                ['==', [load, i64, ['i64->ptr', act], 144], 0]
                            ],
                            [
                                'if',
                                ['or', ['!=', all_p, 0], ['>=', ['-', tk, [load, i64, ['i64->ptr', ['+', e, 24]], 0]], 2]],
                                [
                                    progn,
                                    ['if', ['==', now, 0], ['set!', now, [call, "rt_acr_clock_now", stc]]],
                                    [
                                        'let',
                                        [[dl, i64, [call, "rt_acr_dl_after", now, [load, i64, ['i64->ptr', e], 16]]]],
                                        [store, i64, ['i64->ptr', act], 128, dl],
                                        [
                                            'if',
                                            ['==', [call, "rt_acr_timer_insert_locked", w, act, dl], 0],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', act], 16, 0],
                                                [store, i64, ['i64->ptr', act], 128, 0],
                                                ['call-void', "rt_acr_runq_push_locked", w, act],
                                                ['set!', requeued, 1]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[ke, i64, ['+', ['+', stc, 126488], [shl, kept, 5]]]],
                                    [
                                        'if',
                                        ['!=', ke, e],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', ke], 0, act],
                                            [store, i64, ['i64->ptr', ke], 8, [load, i64, ['i64->ptr', e], 8]],
                                            [store, i64, ['i64->ptr', ke], 16, [load, i64, ['i64->ptr', e], 16]],
                                            [store, i64, ['i64->ptr', ke], 24, [load, i64, ['i64->ptr', e], 24]]
                                        ]
                                    ],
                                    ['set!', kept, ['+', kept, 1]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [store, i64, ['i64->ptr', ['+', stc, 126472]], 0, kept],
                [
                    'if',
                    ['!=', kept, 0],
                    [store, i64, ['i64->ptr', ['+', stc, 126480]], 0, [load, i64, ['i64->ptr', ['+', stc, 126512]], 0]]
                ],
                [ret, requeued, now]
            ]
        ],
        [
            routine,
            "rt_acr_recv_mbox_impl",
            [[dl_ns, i64]],
            '->',
            [val, i64],
            [
                'let',
                [[tc0, i64, ['tc-load', base]]],
                [
                    'let*',
                    [
                        [act0, i64, [load, i64, ['i64->ptr', ['+', tc0, 122888]], 0]],
                        [is_green, i64, ['if', ['!=', act0, 0], 1, 0]],
                        [act, i64, ['if', ['!=', act0, 0], act0, [call, "rt_acr_current_actor"]]],
                        [ts_i, i64, ['ptr->i64', [alloca, 16]]]
                    ],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'if',
                            ['and', ['!=', is_green, 0], ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2]],
                            [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_killed"]], [ret, [nil], 0]]
                        ],
                        [
                            'if',
                            ['!=', is_green, 0],
                            [
                                'let',
                                [[hw, i64, [load, i64, ['i64->ptr', ['+', tc0, 122960]], 0]]],
                                [
                                    'if',
                                    ['!=', hw, 0],
                                    [
                                        'let',
                                        [[word, i64, ['xor', hw, 3]]],
                                        ['store-rel', i64, ['i64->ptr', ['+', tc0, 122960]], 0, 0],
                                        ['if', ['==', ['and', word, 7], 0], [ret, ['i64->val', word], 1]],
                                        ['if', ['==', ['and', word, 7], 2], [ret, [call, "rt_acr_decode_local_down", word], 1]],
                                        [ret, ['if', ['==', word, 6], [true], ['i64->val', word]], 1]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[sp, i64, [load, i64, ['i64->ptr', act], 232]]],
                            [
                                'if',
                                ['!=', sp, 0],
                                [
                                    'let*',
                                    [
                                        [ri, i64, [load, i64, ['i64->ptr', sp], 24]],
                                        [word, i64, [loadx, i64, ['i64->ptr', sp], ri, 8, 40]],
                                        [next_i, i64, ['+', ri, 1]],
                                        [p_car, i64, 0],
                                        [p_cdr, i64, 0]
                                    ],
                                    [
                                        'if',
                                        ['==', word, 4],
                                        [
                                            progn,
                                            ['set!', p_car, [loadx, i64, ['i64->ptr', sp], ['+', ri, 1], 8, 40]],
                                            ['set!', p_cdr, [loadx, i64, ['i64->ptr', sp], ['+', ri, 2], 8, 40]],
                                            ['set!', next_i, ['+', ri, 3]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['<', next_i, [load, i64, ['i64->ptr', sp], 32]],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', sp], 24, next_i],
                                            ['store-rel', i64, ['i64->ptr', act], 224, ['-', [load, i64, ['i64->ptr', act], 224], 1]]
                                        ],
                                        [
                                            progn,
                                            ['store-rel', i64, ['i64->ptr', act], 224, 0],
                                            [store, i64, ['i64->ptr', act], 232, 0],
                                            ['call-void', "rt_w2p_msg_free", sp]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', word, 4],
                                        [
                                            'let',
                                            [
                                                [vc, val, ['if', ['==', p_car, 6], [true], ['i64->val', p_car]]],
                                                [vd, val, ['if', ['==', p_cdr, 6], [true], ['i64->val', p_cdr]]]
                                            ],
                                            [ret, [call, "rt_b_cons", vc, vd], 1]
                                        ]
                                    ],
                                    ['if', ['==', ['and', word, 7], 2], [ret, [call, "rt_acr_decode_local_down", word], 1]],
                                    [ret, ['if', ['==', word, 6], [true], ['i64->val', word]], 1]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[mlk, i64, ['+', act, 64]], [m, i64, 0], [mseq, i64, 0]],
                            ['call-void', "rt_spin_lock", mlk],
                            [
                                'let',
                                [[inline_word, i64, [load, i64, ['i64->ptr', act], 200]]],
                                [
                                    'if',
                                    ['!=', inline_word, 0],
                                    [
                                        'let',
                                        [[word, i64, ['xor', inline_word, 3]]],
                                        [store, i64, ['i64->ptr', act], 200, 0],
                                        [store, i64, ['i64->ptr', act], 168, ['-', [load, i64, ['i64->ptr', act], 168], 1]],
                                        ['call-void', "rt_spin_unlock", mlk],
                                        ['if', ['==', ['and', word, 7], 0], [ret, ['i64->val', word], 1]],
                                        ['if', ['==', ['and', word, 7], 2], [ret, [call, "rt_acr_decode_local_down", word], 1]],
                                        [ret, ['if', ['==', word, 6], [true], ['i64->val', word]], 1]
                                    ]
                                ]
                            ],
                            ['set!', m, [load, i64, ['i64->ptr', act], 72]],
                            [
                                'if',
                                ['!=', m, 0],
                                [
                                    'let',
                                    [
                                        [detach, i64, 1],
                                        [immediate, i64, ['and', [load, i64, ['i64->ptr', m], 16], [shl, 1, 59]]],
                                        [word, i64, 0],
                                        [p_car, i64, 0],
                                        [p_cdr, i64, 0]
                                    ],
                                    [store, i64, ['i64->ptr', act], 168, ['-', [load, i64, ['i64->ptr', act], 168], 1]],
                                    [
                                        'if',
                                        ['!=', immediate, 0],
                                        [
                                            'let*',
                                            [[ri, i64, [load, i64, ['i64->ptr', m], 24]], [next_i, i64, ['+', ri, 1]]],
                                            ['set!', word, [loadx, i64, ['i64->ptr', m], ri, 8, 40]],
                                            [
                                                'if',
                                                ['==', word, 4],
                                                [
                                                    progn,
                                                    ['set!', p_car, [loadx, i64, ['i64->ptr', m], ['+', ri, 1], 8, 40]],
                                                    ['set!', p_cdr, [loadx, i64, ['i64->ptr', m], ['+', ri, 2], 8, 40]],
                                                    ['set!', next_i, ['+', ri, 3]]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['<', next_i, [load, i64, ['i64->ptr', m], 32]],
                                                [
                                                    'let',
                                                    [['end', i64, [load, i64, ['i64->ptr', m], 32]], [j, i64, next_i], [k, i64, 0]],
                                                    [
                                                        while,
                                                        ['<', j, 'end'],
                                                        ['set!', j, ['+', j, ['if', ['==', [loadx, i64, ['i64->ptr', m], j, 8, 40], 4], 3, 1]]],
                                                        ['set!', k, ['+', k, 1]]
                                                    ],
                                                    [store, i64, ['i64->ptr', act], 168, ['-', [load, i64, ['i64->ptr', act], 168], k]],
                                                    ['store-rel', i64, ['i64->ptr', act], 224, k],
                                                    [store, i64, ['i64->ptr', m], 24, next_i],
                                                    ['set!', detach, 2]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['!=', detach, 0],
                                        [
                                            'let',
                                            [[nxt, i64, [load, i64, ['i64->ptr', m], 0]]],
                                            [store, i64, ['i64->ptr', act], 72, nxt],
                                            ['if', ['==', nxt, 0], [store, i64, ['i64->ptr', act], 80, 0]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['!=', immediate, 0],
                                        [
                                            progn,
                                            ['call-void', "rt_spin_unlock", mlk],
                                            ['if', ['==', detach, 2], [store, i64, ['i64->ptr', act], 232, m]],
                                            ['if', ['==', detach, 1], ['call-void', "rt_w2p_msg_free", m]],
                                            [
                                                'if',
                                                ['==', word, 4],
                                                [
                                                    'let',
                                                    [
                                                        [vc, val, ['if', ['==', p_car, 6], [true], ['i64->val', p_car]]],
                                                        [vd, val, ['if', ['==', p_cdr, 6], [true], ['i64->val', p_cdr]]]
                                                    ],
                                                    [ret, [call, "rt_b_cons", vc, vd], 1]
                                                ]
                                            ],
                                            ['if', ['==', ['and', word, 7], 2], [ret, [call, "rt_acr_decode_local_down", word], 1]],
                                            [ret, ['if', ['==', word, 6], [true], ['i64->val', word]], 1]
                                        ]
                                    ]
                                ],
                                ['set!', mseq, [load, i64, ['i64->ptr', act], 152]]
                            ],
                            [
                                'if',
                                ['==', m, 0],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['and', ['!=', is_green, 0], ['==', dl_ns, -1]],
                                        ['if', ['!=', [call, "rt_acr_try_recv_handoff", act], 0], [continue]],
                                        ['call-void', "rt_spin_unlock", mlk]
                                    ],
                                    ['if', ['==', dl_ns, 0], [ret, [nil], 0]],
                                    [
                                        'let',
                                        [[now, i64, 0]],
                                        [
                                            'if',
                                            ['!=', is_green, 0],
                                            [
                                                'if',
                                                ['!=', dl_ns, -1],
                                                [
                                                    'let',
                                                    [
                                                        [
                                                            stc,
                                                            i64,
                                                            [
                                                                load,
                                                                i64,
                                                                ['i64->ptr', ['+', [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0], 48]],
                                                                0
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['==', is_green, 2], ['==', [load, i64, ['i64->ptr', act], 128], -1]],
                                                        [progn, [store, i64, ['i64->ptr', act], 128, 0], [ret, [nil], 0]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['<', dl_ns, -1],
                                                        [
                                                            'if',
                                                            ['==', is_green, 2],
                                                            ['set!', dl_ns, [call, "rt_acr_dl_after", [call, "rt_acr_clock_now", stc], ['-', -2, dl_ns]]]
                                                        ],
                                                        [
                                                            progn,
                                                            ['if', ['>=', [load, i64, ['i64->ptr', ['+', stc, 126464]], 0], dl_ns], [ret, [nil], 0]],
                                                            ['set!', now, [call, "rt_acr_clock_now", stc]],
                                                            ['if', ['or', ['<', now, 0], ['>=', now, dl_ns]], [ret, [nil], 0]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['>', dl_ns, 0],
                                                [
                                                    progn,
                                                    ['set!', now, [call, "rt_w1s_now_ns"]],
                                                    ['if', ['or', ['<', now, 0], ['>=', now, dl_ns]], [ret, [nil], 0]]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['!=', is_green, 0],
                                            [
                                                'let*',
                                                [
                                                    [tc, i64, ['tc-load', base]],
                                                    [w, i64, [load, i64, ['i64->ptr', ['+', tc, 122896]], 0]],
                                                    [sched_rsp, i64, [load, i64, ['i64->ptr', w], 40]],
                                                    [sched_tc, i64, [load, i64, ['i64->ptr', w], 48]]
                                                ],
                                                [
                                                    'if',
                                                    ['!=', [load, i64, ['i64->ptr', ['+', tc, 69720]], 0], 0],
                                                    ['call-void', "rt_w2p_fut_drain_dead", tc]
                                                ],
                                                [
                                                    'if',
                                                    [
                                                        '>',
                                                        [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0],
                                                        [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_cache"]], 0]
                                                    ],
                                                    ['call-void', "rt_acr_park_evac"]
                                                ],
                                                [store, i64, ['i64->ptr', ['+', tc, 122928]], 0, 6],
                                                [store, i64, ['i64->ptr', ['+', tc, 122936]], 0, dl_ns],
                                                ['call-void', "rt_acr_ctx_switch", ['+', act, 24], sched_rsp, sched_tc],
                                                ['call-void', "rt_acr_finish_handoff"],
                                                ['if', ['!=', [load, i64, ['i64->ptr', act], 248], 0], ['call-void', "rt_acr_park_restore"]],
                                                ['set!', tc0, ['tc-load', base]],
                                                ['set!', is_green, 2]
                                            ],
                                            [
                                                progn,
                                                ['call-void', "rt_acr_sim_release"],
                                                [
                                                    'let',
                                                    [[sp, i64, 0]],
                                                    [
                                                        while,
                                                        ['and', ['<', sp, 4096], ['==', ['load-acq', i64, ['i64->ptr', act], 168], 0]],
                                                        ['set!', sp, ['+', sp, 1]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['>=', sp, 4096],
                                                        [
                                                            progn,
                                                            [xchg, i64, ['i64->ptr', act], 120, 1],
                                                            [
                                                                'if',
                                                                ['>', dl_ns, 0],
                                                                [
                                                                    'let*',
                                                                    [
                                                                        ['rem', i64, ['-', dl_ns, now]],
                                                                        [sec, i64, [udiv, 'rem', 1000000000]],
                                                                        [nsec, i64, ['-', 'rem', ['*', sec, 1000000000]]],
                                                                        [tsp, ptr, ['i64->ptr', ts_i]]
                                                                    ],
                                                                    [store, i64, tsp, 0, sec],
                                                                    [store, i64, tsp, 8, nsec],
                                                                    ['sys-void', futex, ['+', act, 152], 128, mseq, ts_i, 0, 0]
                                                                ],
                                                                ['sys-void', futex, ['+', act, 152], 128, mseq, 0, 0, 0]
                                                            ],
                                                            ['store-rel', i64, ['i64->ptr', act], 120, 0]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [continue]
                                ]
                            ],
                            ['call-void', "rt_spin_unlock", mlk],
                            [
                                'if',
                                ['!=', ['and', [load, i64, ['i64->ptr', m], 16], [shl, 1, 57]], 0],
                                ['let', [[av, val, [call, "rt_acr_mv_adopt", m]]], [ret, av, 1]]
                            ],
                            [
                                'let-mv',
                                [[mv, val], [ok, i64]],
                                [call, "rt_wire_decode", m],
                                ['call-void', "rt_w2p_msg_free", m],
                                [
                                    'let',
                                    [[tc1, i64, ['tc-load', base]]],
                                    [
                                        'if',
                                        ['!=', [load, i64, ['i64->ptr', ['+', tc1, 69720]], 0], 0],
                                        ['call-void', "rt_w2p_fut_drain_dead", tc1]
                                    ]
                                ],
                                ['if', ['!=', ok, 0], [ret, mv, 1]]
                            ]
                        ]
                    ],
                    [ret, [nil], 0]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_self",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let*',
                [
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                    [lid, i64, ['and', [load, i64, ['i64->ptr', act], 0], 4294967295]],
                    [raw, i64, ['or', [shl, nid, 32], lid]],
                    [p, i64, [call, "rt_alloc", 16]]
                ],
                ['if', ['==', p, 0], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                [store, i64, ['i64->ptr', p], 0, 4168],
                [store, i64, ['i64->ptr', p], 8, raw],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_acr_spawn",
            [[fn, val], [args, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_spawn_err"]], [ret, [nil]]]
            ],
            [
                'if',
                ['!=', ['and', ['val->i64', fn], 7], 4],
                [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
            ],
            [
                'if',
                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_inited"]], 0], 0],
                ['call-void', "rt_acr_ensure_sched"]
            ],
            [
                'let*',
                [[fn_keep, val, fn], [args_keep, val, args], [lid, i64, [call, "rt_w2p_alloc_local_id"]]],
                [
                    'if',
                    ['or', ['<=', lid, 0], ['u>=', lid, 4294967295]],
                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_id_ovf"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                        [raw_pid, i64, ['or', [shl, nid, 32], ['and', lid, 4294967295]]],
                        [pid_p, i64, [call, "rt_alloc", 16]]
                    ],
                    ['if', ['==', pid_p, 0], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                    [store, i64, ['i64->ptr', pid_p], 0, 4168],
                    [store, i64, ['i64->ptr', pid_p], 8, raw_pid],
                    [
                        'let',
                        [[pid_val, val, ['i64->val', ['or', pid_p, 5]]]],
                        [
                            'let-mv',
                            [[stag, i64], [sw0, i64], [sw1, i64]],
                            [call, "rt_acr_sarg_try_inline", args_keep],
                            [
                                'let*',
                                [
                                    [amsg, i64, ['if', ['>=', stag, 0], stag, [call, "rt_wire_encode", args_keep, 256]]],
                                    [max_l, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_max_live"]], 0]],
                                    [prev_l, i64, [xadd, i64, ['i64->ptr', ['sym-addr', "acr_live_actors"]], 0, 1]]
                                ],
                                [
                                    'if',
                                    ['>=', prev_l, max_l],
                                    [
                                        progn,
                                        [xadd, i64, ['i64->ptr', ['sym-addr', "acr_live_actors"]], 0, -1],
                                        ['if', ['u>', amsg, 15], ['call-void', "rt_w2p_msg_free", amsg]],
                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_max_live"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]],
                                        [warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]],
                                        [cur_w, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]],
                                        [widx, i64, ['if', ['!=', cur_w, 0], [load, i64, ['i64->ptr', cur_w], 72], 0]],
                                        [moff, i64, ['if', ['!=', cur_w, 0], 152, 56]]
                                    ],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['>', nw, 1],
                                            ['or', ['==', cur_w, 0], ['>=', ['load-acq', i64, ['i64->ptr', cur_w], 152], 64]]
                                        ],
                                        [
                                            'let*',
                                            [
                                                [s, i64, [xadd, i64, ['i64->ptr', ['sym-addr', "acr_rr_seed"]], 0, 1]],
                                                [i1, i64, [urem, s, nw]],
                                                [h, i64, [shr, ['*', s, 2654435761], 16]],
                                                [i2, i64, [urem, ['+', ['+', i1, 1], [urem, h, ['-', nw, 1]]], nw]],
                                                [l1, i64, ['load-acq', i64, ['i64->ptr', ['+', warr, ['*', i1, 192]]], moff]],
                                                [l2, i64, ['load-acq', i64, ['i64->ptr', ['+', warr, ['*', i2, 192]]], moff]],
                                                [pick, i64, ['if', ['<=', l1, l2], i1, i2]]
                                            ],
                                            [
                                                'set!',
                                                widx,
                                                ['if', ['and', ['!=', cur_w, 0], ['==', pick, widx]], [urem, ['+', pick, 1], nw], pick]
                                            ]
                                        ]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [w, i64, ['+', warr, ['*', widx, 192]]],
                                            [stk_bytes, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_stack_bytes"]], 0]],
                                            [nur_bytes, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nursery_bytes"]], 0]],
                                            [slab, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_slab_enabled"]], 0]],
                                            [stk, i64, 0],
                                            [tc, i64, 0],
                                            [ns0, i64, 0],
                                            [rb0, i64, 0]
                                        ],
                                        [
                                            'if',
                                            ['and', ['==', slab, 0], ['>', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_pool_cap"]], 0], 0]],
                                            [
                                                'let',
                                                [[pk, i64, 0]],
                                                [
                                                    while,
                                                    ['<', pk, nw],
                                                    [
                                                        'let',
                                                        [[pw, i64, ['+', warr, ['*', [urem, ['+', widx, pk], nw], 192]]]],
                                                        [
                                                            'if',
                                                            ['>', ['load-acq', i64, ['i64->ptr', pw], 136], 0],
                                                            [
                                                                'let-mv',
                                                                [[ptc, i64], [psb, i64], [pns, i64], [prb, i64]],
                                                                [call, "rt_acr_pool_pop", pw, stk_bytes],
                                                                [
                                                                    'if',
                                                                    ['!=', ptc, 0],
                                                                    [progn, ['set!', tc, ptc], ['set!', stk, psb], ['set!', ns0, pns], ['set!', rb0, prb], [break]]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    ['set!', pk, ['+', pk, 1]]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', tc, 0],
                                                ['or', ['==', slab, 0], ['<=', prev_l, [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_cache"]], 0]]]
                                            ],
                                            [
                                                'let-mv',
                                                [[astk, i64], [atc, i64], [ans, i64], [arb, i64]],
                                                [call, "rt_acr_alloc_actor_region"],
                                                ['set!', stk, astk],
                                                ['set!', tc, atc],
                                                ['set!', ns0, ans],
                                                ['set!', rb0, arb],
                                                [
                                                    'if',
                                                    ['==', stk, 0],
                                                    [
                                                        progn,
                                                        [xadd, i64, ['i64->ptr', ['sym-addr', "acr_live_actors"]], 0, -1],
                                                        ['if', ['u>', amsg, 15], ['call-void', "rt_w2p_msg_free", amsg]],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_spawn_err"]],
                                                        [ret, [nil]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', slab, 0],
                                            [progn, ['set!', ns0, ['+', tc, 123008]], ['set!', rb0, ['+', ns0, nur_bytes]]],
                                            [
                                                'if',
                                                ['!=', [call, "rt_acr_fn_needs_tc", fn_keep], 0],
                                                [
                                                    progn,
                                                    ['set!', tc, [call, "rt_acr_tc_fresh"]],
                                                    [
                                                        'if',
                                                        ['==', tc, 0],
                                                        [
                                                            progn,
                                                            ['call-void', "rt_acr_free_actor_region", stk, 0, ns0, rb0, stk_bytes],
                                                            [xadd, i64, ['i64->ptr', ['sym-addr', "acr_live_actors"]], 0, -1],
                                                            ['if', ['u>', amsg, 15], ['call-void', "rt_w2p_msg_free", amsg]],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_msg_spawn_err"]],
                                                            [ret, [nil]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[c_fn, val, fn_keep], [cap_b, i64, 0], [cap_bump, i64, 0], [cap_e, i64, 0]],
                                            [
                                                'if',
                                                ['or', ['==', slab, 0], ['!=', tc, 0]],
                                                [
                                                    'let-mv',
                                                    [[cf, val], [cb, i64], [cbump, i64], [ce, i64]],
                                                    [call, "rt_w2p_copy_capture", fn_keep, tc],
                                                    ['set!', c_fn, cf],
                                                    ['set!', cap_b, cb],
                                                    ['set!', cap_bump, cbump],
                                                    ['set!', cap_e, ce]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [[act, i64, ['if', ['<', cap_b, 0], 0, [call, "rt_acr_desc_alloc"]]]],
                                                [
                                                    'if',
                                                    ['==', act, 0],
                                                    [
                                                        progn,
                                                        [
                                                            'if',
                                                            ['!=', tc, 0],
                                                            [
                                                                progn,
                                                                ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
                                                                ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                                                                ['call-void', "rt_w2p_fut_drain_dead", tc],
                                                                ['call-void', "rt_w1s_fut_weak_unmap_tab", tc],
                                                                ['if', ['!=', slab, 0], ['call-void', "rt_acr_tc_put", tc]]
                                                            ]
                                                        ],
                                                        ['if', ['>', cap_b, 0], ['sys-void', munmap, cap_b, ['-', cap_e, cap_b]]],
                                                        ['call-void', "rt_acr_free_actor_region", stk, tc, ns0, rb0, stk_bytes],
                                                        [xadd, i64, ['i64->ptr', ['sym-addr', "acr_live_actors"]], 0, -1],
                                                        ['if', ['u>', amsg, 15], ['call-void', "rt_w2p_msg_free", amsg]],
                                                        [
                                                            'if',
                                                            ['<', cap_b, 0],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_msg_cap_err"]],
                                                            ['call-void', "rt_gc_oom"]
                                                        ],
                                                        [ret, [nil]]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['>', cap_b, 0],
                                                    [
                                                        'let',
                                                        [[tp, ptr, ['i64->ptr', tc]]],
                                                        [store, i64, tp, 40, cap_b],
                                                        [store, i64, tp, 48, cap_e],
                                                        [store, i64, tp, 56, cap_bump],
                                                        [store, i64, tp, 64, 0],
                                                        [store, i64, tp, 72, 0]
                                                    ]
                                                ],
                                                ['if', ['u>', amsg, 15], ['set!', amsg, [call, "rt_acr_sarg_compact", amsg]]],
                                                [
                                                    'let',
                                                    [[ap, ptr, ['i64->ptr', act]]],
                                                    [store, i64, ap, 0, lid],
                                                    [store, i64, ap, 8, widx],
                                                    [store, i64, ap, 16, 0],
                                                    [store, i64, ap, 32, tc],
                                                    [store, i64, ap, 40, stk],
                                                    [store, i64, ap, 48, stk_bytes],
                                                    ['store-rel', i64, ap, 88, 1],
                                                    [store, val, ap, 104, c_fn],
                                                    [store, i64, ap, 112, amsg],
                                                    [
                                                        'if',
                                                        ['and', ['!=', amsg, 0], ['u<=', amsg, 15]],
                                                        [progn, [store, i64, ap, 224, sw0], [store, i64, ap, 232, sw1]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['!=', slab, 0],
                                                        [store, i64, ap, 24, 0],
                                                        [
                                                            'let',
                                                            [[srsp, i64, [call, "rt_acr_init_tc", act, w, ns0, rb0]]],
                                                            [store, i64, ['i64->ptr', act], 24, srsp]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['!=', cur_w, 0],
                                                    [
                                                        'let',
                                                        [[old_cached, i64, [load, i64, ['i64->ptr', cur_w], 104]]],
                                                        [store, i64, ['i64->ptr', act], 208, 2],
                                                        [store, i64, ['i64->ptr', cur_w], 104, act],
                                                        [store, i64, ['i64->ptr', cur_w], 112, lid],
                                                        ['if', ['!=', old_cached, 0], ['call-void', "rt_acr_desc_release", old_cached]]
                                                    ]
                                                ],
                                                [xadd, i64, ['i64->ptr', w], 56, 1],
                                                ['call-void', "rt_acr_tbl_insert", act],
                                                ['call-void', "rt_spin_lock", w],
                                                ['call-void', "rt_acr_runq_push_locked", w, act],
                                                [
                                                    'let',
                                                    [
                                                        [
                                                            sim_main,
                                                            b1,
                                                            [
                                                                'and',
                                                                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_seed"]], 0], 0],
                                                                ['==', [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122888]], 0], 0],
                                                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_started"]], 0], 0]
                                                            ]
                                                        ],
                                                        [queued, b1, ['!=', [load, i64, ['i64->ptr', w], 8], [load, i64, ['i64->ptr', w], 16]]]
                                                    ],
                                                    [
                                                        'let',
                                                        [[wake, i64, ['if', ['or', sim_main, ['==', w, cur_w]], 0, [call, "rt_acr_claim_worker_wake_ex", w]]]],
                                                        ['call-void', "rt_spin_unlock", w],
                                                        ['if', ['!=', wake, 0], ['call-void', "rt_acr_signal_worker", w, wake]],
                                                        ['if', ['or', queued, ['==', wake, 0]], ['call-void', "rt_acr_wake_sleeping_peer", w]]
                                                    ]
                                                ],
                                                [ret, pid_val]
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
            routine,
            "rt_acr_send",
            [[pid, val], [msg, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wp, i64, ['val->i64', pid]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_not_pid"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[raw_pid, i64, [load, i64, ['i64->ptr', ['-', wp, 5]], 8]]],
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                        ['call-void', "rt_w2p_enter_multicore"]
                    ],
                    [
                        'let*',
                        [
                            [cur_tc, i64, ['tc-load', base]],
                            [cur_act, i64, [load, i64, ['i64->ptr', ['+', cur_tc, 122888]], 0]]
                        ],
                        ['if', ['==', cur_act, 0], [call, "rt_acr_current_actor"]],
                        [
                            'let',
                            [
                                [dst_node, i64, [shr, raw_pid, 32]],
                                [dst_local, i64, ['and', raw_pid, 4294967295]],
                                [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                            ],
                            [
                                'if',
                                ['and', ['!=', dst_node, my_node], ['!=', dst_node, 0]],
                                [tailcall, "rt_acr_node_send_remote", raw_pid, dst_node, msg]
                            ],
                            [
                                'let',
                                [
                                    [mw, i64, ['val->i64', msg]],
                                    [pair_buf, i64, ['ptr->i64', [alloca, 16]]],
                                    [imm, i64, 1],
                                    [enc, i64, 0]
                                ],
                                [
                                    'if',
                                    ['==', ['and', mw, 7], 0],
                                    ['set!', enc, mw],
                                    [
                                        'let',
                                        [[true_w, i64, ['val->i64', [true]]]],
                                        [
                                            'if',
                                            ['or', ['==', ['and', mw, 7], 3], ['==', mw, 7], ['==', mw, true_w]],
                                            ['set!', enc, ['if', ['==', mw, true_w], 6, mw]],
                                            [
                                                progn,
                                                ['set!', imm, 0],
                                                [
                                                    'if',
                                                    ['==', ['and', mw, 7], 1],
                                                    [
                                                        'let',
                                                        [
                                                            [cw, i64, [load, i64, ['i64->ptr', ['-', mw, 1]], 8]],
                                                            [dw, i64, [load, i64, ['i64->ptr', ['-', mw, 1]], 16]]
                                                        ],
                                                        [
                                                            'if',
                                                            [
                                                                'and',
                                                                ['or', ['==', ['and', cw, 7], 0], ['==', ['and', cw, 7], 3], ['==', cw, 7], ['==', cw, true_w]],
                                                                ['or', ['==', ['and', dw, 7], 0], ['==', ['and', dw, 7], 3], ['==', dw, 7], ['==', dw, true_w]]
                                                            ],
                                                            [
                                                                progn,
                                                                [store, i64, ['i64->ptr', pair_buf], 0, ['if', ['==', cw, true_w], 6, cw]],
                                                                [store, i64, ['i64->ptr', pair_buf], 8, ['if', ['==', dw, true_w], 6, dw]],
                                                                ['set!', imm, 2],
                                                                ['set!', enc, pair_buf]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                ['if', ['==', imm, 0], ['set!', enc, [call, "rt_wire_encode", msg, 256]]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [is_main, b1, ['==', dst_local, 1]],
                                        [
                                            ac,
                                            i64,
                                            [
                                                'if',
                                                ['and', ['not', is_main], ['!=', cur_act, 0]],
                                                [load, i64, ['i64->ptr', ['+', cur_tc, 122944]], 0],
                                                0
                                            ]
                                        ],
                                        [
                                            ac_hit,
                                            b1,
                                            [
                                                'and',
                                                ['!=', ac, 0],
                                                ['==', [load, i64, ['i64->ptr', ['+', cur_tc, 122952]], 0], dst_local],
                                                ['!=', ['load-acq', i64, ['i64->ptr', ac], 88], 0]
                                            ]
                                        ],
                                        [
                                            cur_w,
                                            i64,
                                            [
                                                'if',
                                                ['and', ['not', is_main], ['not', ac_hit], ['!=', cur_act, 0]],
                                                [load, i64, ['i64->ptr', ['+', cur_tc, 122896]], 0],
                                                0
                                            ]
                                        ],
                                        [wc, i64, ['if', ['!=', cur_w, 0], [load, i64, ['i64->ptr', cur_w], 104], 0]],
                                        [
                                            wc_hit,
                                            b1,
                                            [
                                                'and',
                                                ['!=', wc, 0],
                                                ['==', [load, i64, ['i64->ptr', cur_w], 112], dst_local],
                                                ['!=', ['load-acq', i64, ['i64->ptr', wc], 88], 0]
                                            ]
                                        ],
                                        [cache_hit, b1, ['or', ac_hit, wc_hit]],
                                        [
                                            act,
                                            i64,
                                            [
                                                'if',
                                                is_main,
                                                ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_main_act"]], 0],
                                                ['if', ac_hit, ac, ['if', wc_hit, wc, [call, "rt_acr_tbl_lookup", dst_local]]]
                                            ]
                                        ],
                                        [dres, i64, 0]
                                    ],
                                    [
                                        'if',
                                        ['!=', act, 0],
                                        [
                                            progn,
                                            ['set!', dres, [call, "rt_acr_deliver_msg", act, enc, imm]],
                                            [
                                                'if',
                                                ['and', ['not', is_main], ['not', cache_hit]],
                                                [
                                                    'if',
                                                    ['!=', cur_act, 0],
                                                    [
                                                        'let',
                                                        [[old_ac, i64, [load, i64, ['i64->ptr', ['+', cur_tc, 122944]], 0]]],
                                                        [store, i64, ['i64->ptr', ['+', cur_tc, 122944]], 0, act],
                                                        [store, i64, ['i64->ptr', ['+', cur_tc, 122952]], 0, dst_local],
                                                        ['if', ['!=', old_ac, 0], ['call-void', "rt_acr_desc_release", old_ac]]
                                                    ],
                                                    ['call-void', "rt_acr_desc_release", act]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['if', ['and', ['<=', dres, 0], ['==', imm, 0]], ['call-void', "rt_w2p_msg_free", enc]],
                                    ['if', ['==', dres, -2], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                                    [
                                        'if',
                                        ['<', dres, 0],
                                        [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_mbox_full"]], [ret, [nil]]]
                                    ],
                                    [ret, msg]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_mv_detach",
            [[msg, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[mw, i64, ['val->i64', msg]]],
                ['if', ['!=', ['and', mw, 7], 5], [ret, 0]],
                [
                    'let*',
                    [
                        [obj, i64, ['-', mw, 5]],
                        [hdr, i64, [load, i64, ['i64->ptr', obj], 0]],
                        [sub, i64, ['and', hdr, 255]],
                        [totb, i64, [shr, hdr, 8]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['and', ['!=', sub, 136], ['!=', sub, 56]],
                            ['u<', totb, 65536],
                            ['u>', totb, 268435472],
                            ['!=', totb, ['+', 16, [shl, [load, i64, ['i64->ptr', obj], 8], 3]]]
                        ],
                        [ret, 0]
                    ],
                    [
                        'let',
                        [
                            [ns, i64, ['tc-load', 'nursery-start']],
                            [ne, i64, ['tc-load', 'nursery-end']],
                            [os, i64, ['tc-load', 'old-start']],
                            [ob, i64, ['tc-load', 'old-bump']]
                        ],
                        [
                            'if',
                            [
                                'not',
                                [
                                    'or',
                                    ['and', ['!=', ns, 0], ['u>=', obj, ns], ['u<=', ['+', obj, totb], ne]],
                                    ['and', ['!=', os, 0], ['u>=', obj, os], ['u<=', ['+', obj, totb], ob]]
                                ]
                            ],
                            [ret, 0]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [
                                a,
                                i64,
                                ['if', ['==', ['arch-id'], 1], ['and', ['+', obj, 16399], -16384], ['and', ['+', obj, 4111], -4096]]
                            ],
                            [
                                b,
                                i64,
                                ['if', ['==', ['arch-id'], 1], ['and', ['+', obj, totb], -16384], ['and', ['+', obj, totb], -4096]]
                            ],
                            [len, i64, ['-', b, a]],
                            [h, i64, ['-', a, obj]],
                            [tl, i64, ['-', ['+', obj, totb], b]],
                            [tok, i64, [call, "rt_w2p_msg_alloc", ['+', 40, ['+', h, tl]]]],
                            [os, i64, ['tc-load', 'old-start']],
                            [
                                pinned,
                                i64,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', os, 0],
                                        ['u>=', obj, os],
                                        ['u<=', ['+', obj, totb], ['tc-load', 'old-bump']],
                                        ['==', ['and', ['tc-load', 'old-alt-start'], 1], 0]
                                    ],
                                    0,
                                    1
                                ]
                            ]
                        ],
                        ['if', ['==', tok, 0], [ret, 0]],
                        [
                            'let',
                            [[pg, i64, -1]],
                            [
                                impl,
                                [
                                    'x86-64',
                                    [
                                        'if',
                                        ['!=', [call, "rt_acr_mv_pin_ok", pinned], 0],
                                        ['set!', pg, [call, "rt_acr_sys_mremap", a, len, len, 5, 0]]
                                    ]
                                ],
                                [portable, ['set!', pg, -1]]
                            ],
                            [
                                'if',
                                ['or', ['<=', pg, 0], ['u>', pg, -4096], ['!=', ['and', pg, 4095], 0]],
                                [
                                    progn,
                                    ['set!', pg, [sys, mmap, 0, len, 3, 34, -1, 0]],
                                    [
                                        'if',
                                        ['or', ['<=', pg, 0], ['u>', pg, -4096]],
                                        [progn, ['call-void', "rt_w2p_msg_free", tok], [ret, 0]]
                                    ],
                                    [memcpy, ['i64->ptr', pg], ['i64->ptr', a], len],
                                    ['call-void', "rt_acr_madvise_inward", a, b]
                                ]
                            ],
                            [memcpy, ['i64->ptr', ['+', tok, 64]], ['i64->ptr', obj], h],
                            [memcpy, ['i64->ptr', ['+', ['+', tok, 64], h]], ['i64->ptr', b], tl],
                            [store, i64, ['i64->ptr', obj], 0, ['or', 4096, sub]],
                            [store, i64, ['i64->ptr', obj], 8, 0],
                            [store, i64, ['i64->ptr', obj], 16, ['or', [shl, ['-', totb, 16], 8], 16]],
                            [store, i64, ['i64->ptr', tok], 16, [shl, 1, 57]],
                            [store, i64, ['i64->ptr', tok], 24, pg],
                            [store, i64, ['i64->ptr', tok], 32, len],
                            [store, i64, ['i64->ptr', tok], 40, h],
                            [store, i64, ['i64->ptr', tok], 48, tl],
                            [store, i64, ['i64->ptr', tok], 56, totb],
                            [ret, tok]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_mv_drop",
            [[m, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[pg, i64, [load, i64, ['i64->ptr', m], 24]]],
                ['if', ['!=', pg, 0], ['sys-void', munmap, pg, [load, i64, ['i64->ptr', m], 32]]]
            ],
            [tailcall, "rt_w2p_msg_free", m]
        ],
        [
            routine,
            "rt_acr_mv_pin_ok",
            [[pinned, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', pinned, 0], [ret, 1]],
            ['if', ['<=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_mv_pin_budget"]], 0], 0], [ret, 0]],
            [ret, ['if', ['>', [xadd, i64, ['i64->ptr', ['sym-addr', "acr_mv_pin_budget"]], 0, -1], 0], 1, 0]]
        ],
        [
            routine,
            "rt_acr_mv_old_bump",
            [[sz0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>', sz0, 536870912], [ret, 0]],
            [
                'let*',
                [
                    [sz, i64, ['if', ['<=', sz0, 0], 8, ['and', ['+', sz0, 7], -8]]],
                    [os, i64, ['tc-load', 'old-start']]
                ],
                [
                    'if',
                    ['==', os, 0],
                    [
                        'let*',
                        [[alt_s, i64, ['tc-load', 'old-alt-start']], [alt_e, i64, ['tc-load', 'old-alt-end']]],
                        [
                            'if',
                            ['!=', ['and', alt_s, 1], 0],
                            ['call-void', "rt_w1s_ring_leave", 0, 0],
                            [
                                'if',
                                ['and', ['!=', alt_s, 0], ['u>', alt_e, alt_s]],
                                [
                                    progn,
                                    ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]],
                                    ['tc-store', 'old-alt-start', 0],
                                    ['tc-store', 'old-alt-end', 0]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [nsz, i64, ['tc-load', 'nursery-size']],
                                [base_sz, i64, ['if', ['u>', nsz, 1048576], nsz, 1048576]],
                                [need_sz, i64, ['and', ['+', sz, 4095], -4096]],
                                [isz, i64, ['if', ['u<', base_sz, need_sz], need_sz, base_sz]]
                            ],
                            ['if', ['==', [call, "rt_w1s_old_try_init", isz], 0], [ret, 0]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[ob, i64, ['tc-load', 'old-bump']], [oe, i64, ['tc-load', 'old-end']]],
                    [
                        'if',
                        ['u>', ['+', ob, sz], oe],
                        [
                            'let*',
                            [
                                [tc, i64, ['tc-load', base]],
                                [os1, i64, ['tc-load', 'old-start']],
                                [ns, i64, ['tc-load', 'nursery-start']],
                                [cur_hp, i64, ['hp-get']],
                                [used_n, i64, ['if', ['and', ['!=', ns, 0], ['u>=', cur_hp, ns]], ['-', cur_hp, ns], 0]],
                                [old_used, i64, ['if', ['u>=', ob, os1], ['-', ob, os1], 0]],
                                [need0, i64, ['+', ['+', ['+', old_used, used_n], sz], 4096]],
                                [min_sz, i64, ['and', ['+', need0, 4095], -4096]]
                            ],
                            ['if', ['u>', min_sz, 4294967296], [ret, 0]],
                            [
                                'if',
                                ['or', ['==', ['and', ['tc-load', 'old-alt-start'], 1], 0], ['u>', min_sz, 1073741824]],
                                [
                                    'let',
                                    [[pm, i64, [sys, mmap, 0, min_sz, 3, 34, -1, 0]]],
                                    ['if', ['or', ['<=', pm, 0], ['u>', pm, -4096]], [ret, 0]],
                                    ['sys-void', munmap, pm, min_sz]
                                ]
                            ],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                                [
                                    'let',
                                    [[cur_hp, i64, ['hp-get']], [sbhp, i64, [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                    [
                                        'if',
                                        ['u>', cur_hp, sbhp],
                                        [
                                            'let',
                                            [[used, i64, ['-', cur_hp, sbhp]], [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]],
                                            ['if', ['u>', used, mlft], [progn, [store, i64, ['i64->ptr', ['+', tc, 336]], 0, 0], [ret, 0]]],
                                            [store, i64, ['i64->ptr', ['+', tc, 336]], 0, ['-', mlft, used]],
                                            [store, i64, ['i64->ptr', ['+', tc, 408]], 0, cur_hp]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[orig_hl, i64, [load, i64, ['i64->ptr', ['+', tc, 368]], 0]]],
                                        ['if', ['!=', orig_hl, 0], ['hl-set', orig_hl]]
                                    ]
                                ]
                            ],
                            ['tc-store', 'is-major', sz],
                            ['call-void', "rt_gc_entry"],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                                [
                                    'let*',
                                    [
                                        [nhp, i64, ['hp-get']],
                                        [nhl, i64, ['hl-get']],
                                        [mlft2, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]],
                                        [avail2, i64, ['if', ['u>=', nhl, nhp], ['-', nhl, nhp], 0]]
                                    ],
                                    [store, i64, ['i64->ptr', ['+', tc, 368]], 0, nhl],
                                    [store, i64, ['i64->ptr', ['+', tc, 408]], 0, nhp],
                                    [store, i64, ['i64->ptr', ['+', tc, 416]], 0, nhp],
                                    ['if', ['u<', mlft2, avail2], ['hl-set', ['+', nhp, mlft2]]]
                                ]
                            ],
                            ['set!', ob, ['tc-load', 'old-bump']],
                            ['set!', oe, ['tc-load', 'old-end']],
                            ['if', ['or', ['==', ['tc-load', 'old-start'], 0], ['u>', ['+', ob, sz], oe]], [ret, 0]]
                        ]
                    ],
                    ['tc-store', 'old-bump', ['+', ob, sz]],
                    ['tc-store', 'gc-bytes-alloc', ['+', ['tc-load', 'gc-bytes-alloc'], sz]],
                    [ret, ob]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_mv_adopt",
            [[m, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [tc, i64, ['tc-load', base]],
                    [pg, i64, [load, i64, ['i64->ptr', m], 24]],
                    [len, i64, [load, i64, ['i64->ptr', m], 32]],
                    [h, i64, [load, i64, ['i64->ptr', m], 40]],
                    [tl, i64, [load, i64, ['i64->ptr', m], 48]],
                    [totb, i64, [load, i64, ['i64->ptr', m], 56]],
                    [al, i64, ['if', ['u>=', totb, 4194304], 2097152, ['if', ['==', ['arch-id'], 1], 16384, 4096]]],
                    [sz, i64, ['+', totb, al]]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, pg],
                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, len],
                [store, i64, ['i64->ptr', ['+', tc, 65504]], 0, m],
                [store, i64, ['i64->ptr', ['+', tc, 65512]], 0, [load, i64, ['i64->ptr', m], 8]],
                [
                    'let',
                    [[p, i64, [call, "rt_acr_mv_old_bump", sz]]],
                    [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 65504]], 0, 0],
                    [store, i64, ['i64->ptr', ['+', tc, 65512]], 0, 0],
                    [
                        'if',
                        ['==', p, 0],
                        [progn, ['call-void', "rt_acr_mv_drop", m], ['call-void', "rt_gc_oom"], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [
                            [q2, i64, ['+', p, ['and', ['-', ['-', pg, h], p], ['-', al, 1]]]],
                            [dst, i64, ['+', q2, h]],
                            [gap, i64, ['-', q2, p]],
                            [tail, i64, ['-', ['+', p, sz], ['+', q2, totb]]]
                        ],
                        ['if', ['!=', gap, 0], [store, i64, ['i64->ptr', p], 0, ['or', [shl, gap, 8], 16]]],
                        ['if', ['!=', tail, 0], [store, i64, ['i64->ptr', ['+', q2, totb]], 0, ['or', [shl, tail, 8], 16]]],
                        [
                            'let',
                            [
                                [
                                    rc,
                                    i64,
                                    [
                                        'if',
                                        ['==', [call, "rt_acr_mv_pin_ok", ['and', ['tc-load', 'old-alt-start'], 1]], 0],
                                        -22,
                                        [call, "rt_acr_sys_mremap", pg, len, len, 3, dst]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['==', rc, dst],
                                [store, i64, ['i64->ptr', m], 24, 0],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['and', ['!=', rc, -22], ['!=', rc, -1], ['!=', rc, -38], ['!=', rc, -13]],
                                        [
                                            'let',
                                            [[rr, i64, [sys, mmap, dst, len, 3, 1048610, -1, 0]]],
                                            [
                                                'if',
                                                ['!=', rr, dst],
                                                [
                                                    progn,
                                                    ['if', ['and', ['>', rr, 0], ['u<=', rr, -4096]], ['sys-void', munmap, rr, len]],
                                                    [
                                                        'if',
                                                        ['!=', ['and', ['tc-load', 'old-alt-start'], 1], 0],
                                                        ['call-void', "rt_w1s_ring_leave", ['tc-load', 'old-start'], ['tc-load', 'old-end']]
                                                    ],
                                                    ['call-void', "rt_acr_mv_drop", m],
                                                    [
                                                        'if',
                                                        ['or', ['==', rc, -12], ['==', rr, -12]],
                                                        ['call-void', "rt_gc_oom"],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_mv_remap"]]
                                                    ],
                                                    [ret, [nil]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [memcpy, ['i64->ptr', dst], ['i64->ptr', pg], len]
                                ]
                            ]
                        ],
                        [memcpy, ['i64->ptr', q2], ['i64->ptr', ['+', m, 64]], h],
                        [memcpy, ['i64->ptr', ['+', dst, len]], ['i64->ptr', ['+', ['+', m, 64], h]], tl],
                        ['call-void', "rt_acr_mv_drop", m],
                        [ret, ['i64->val', ['or', q2, 5]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_send_move",
            [[pid, val], [msg, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wp, i64, ['val->i64', pid]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    [tailcall, "rt_acr_send", pid, msg]
                ],
                [
                    'let*',
                    [
                        [raw_pid, i64, [load, i64, ['i64->ptr', ['-', wp, 5]], 8]],
                        [dst_node, i64, [shr, raw_pid, 32]],
                        [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                    ],
                    ['if', ['and', ['!=', dst_node, my_node], ['!=', dst_node, 0]], [tailcall, "rt_acr_send", pid, msg]],
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                        ['call-void', "rt_w2p_enter_multicore"]
                    ],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', ['tc-load', base]], 122888], 0],
                        [call, "rt_acr_current_actor"]
                    ],
                    [
                        'let',
                        [[tok, i64, [call, "rt_acr_mv_detach", msg]]],
                        ['if', ['==', tok, 0], [tailcall, "rt_acr_send", pid, msg]],
                        [
                            'let*',
                            [
                                [dst_local, i64, ['and', raw_pid, 4294967295]],
                                [is_main, b1, ['==', dst_local, 1]],
                                [
                                    act,
                                    i64,
                                    [
                                        'if',
                                        is_main,
                                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_main_act"]], 0],
                                        [call, "rt_acr_tbl_lookup", dst_local]
                                    ]
                                ],
                                [dres, i64, 0]
                            ],
                            [
                                'if',
                                ['!=', act, 0],
                                [
                                    progn,
                                    ['set!', dres, [call, "rt_acr_deliver_msg", act, tok, 0]],
                                    ['if', ['not', is_main], ['call-void', "rt_acr_desc_release", act]]
                                ]
                            ],
                            ['if', ['<=', dres, 0], ['call-void', "rt_acr_mv_drop", tok]],
                            ['if', ['==', dres, -2], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                            [
                                'if',
                                ['<', dres, 0],
                                [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_mbox_full"]], [ret, [nil]]]
                            ],
                            [ret, msg]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_recv_vec_kind",
            [[ms, val], [sub, i64]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wm, i64, ['val->i64', ms]], [v, val, [nil]]],
                ['if', ['!=', ['and', wm, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'if',
                    ['<', wm, 0],
                    ['set!', v, [call, "rt_acr_recv"]],
                    [
                        'let',
                        [[r, val, [call, "rt_acr_recv_timeout", ms]]],
                        [
                            'if',
                            ['==', ['val->i64', r], 7],
                            [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_mv_timeout"]], [ret, [nil]]]
                        ],
                        ['set!', v, [load, val, ['i64->ptr', ['-', ['val->i64', r], 1]], 16]]
                    ]
                ],
                [
                    'let',
                    [[vw, i64, ['val->i64', v]]],
                    [
                        'if',
                        [
                            'or',
                            ['!=', ['and', vw, 7], 5],
                            ['!=', ['and', [load, i64, ['i64->ptr', ['-', vw, 5]], 0], 255], sub]
                        ],
                        [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_mv_kind"]], [ret, [nil]]]
                    ],
                    [ret, v]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_recv_i64_vec",
            [[ms, val]],
            '->',
            [val],
            [tailcall, "rt_acr_recv_vec_kind", ms, 136]
        ],
        [
            routine,
            "rt_acr_recv_f64_vec",
            [[ms, val]],
            '->',
            [val],
            [tailcall, "rt_acr_recv_vec_kind", ms, 56]
        ],
        [
            routine,
            "rt_acr_recv_slow",
            nil,
            '->',
            [val],
            ['let-mv', [[mv, val], [ok, i64]], [call, "rt_acr_recv_mbox_impl", -1], [ret, mv]]
        ],
        [
            routine,
            "rt_acr_recv",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[st, val, ['tc-load', 'root-stash']]],
                [
                    'if',
                    ['==', ['and', ['val->i64', st], 7], 1],
                    [
                        'let',
                        [
                            [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 8]],
                            [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 16]]
                        ],
                        ['if', ['!=', ['and', ['val->i64', hd], 7], 1], [tailcall, "rt_w2p_err_type_val"]],
                        ['tc-store', 'root-stash', tl],
                        [ret, [load, val, ['i64->ptr', ['-', ['val->i64', hd], 1]], 8]]
                    ]
                ]
            ],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [act, i64, [load, i64, ['i64->ptr', ['+', tc, 122888]], 0]]],
                [
                    'if',
                    ['and', ['!=', act, 0], ['!=', ['load-acq', i64, ['i64->ptr', act], 192], 2]],
                    [
                        progn,
                        [
                            'let',
                            [[hw, i64, [load, i64, ['i64->ptr', ['+', tc, 122960]], 0]]],
                            [
                                'if',
                                ['!=', hw, 0],
                                [
                                    'let',
                                    [[word, i64, ['xor', hw, 3]]],
                                    ['store-rel', i64, ['i64->ptr', ['+', tc, 122960]], 0, 0],
                                    ['if', ['==', ['and', word, 7], 0], [ret, ['i64->val', word]]],
                                    ['if', ['==', ['and', word, 7], 2], [ret, [call, "rt_acr_decode_local_down", word]]],
                                    [ret, ['if', ['==', word, 6], [true], ['i64->val', word]]]
                                ]
                            ]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['==', [load, i64, ['i64->ptr', act], 232], 0],
                                [
                                    '<=',
                                    [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_attached"]], 0],
                                    [load, i64, ['i64->ptr', ['sym-addr', "acr_tc_cache"]], 0]
                                ]
                            ],
                            [
                                'let',
                                [[mlk, i64, ['+', act, 64]]],
                                ['if', ['!=', [xchg, i64, ['i64->ptr', mlk], 0, 1], 0], ['call-void', "rt_spin_lock", mlk]],
                                [
                                    'if',
                                    ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2],
                                    [progn, ['store-rel', i64, ['i64->ptr', mlk], 0, 0], [tailcall, "rt_acr_recv_slow"]]
                                ],
                                [
                                    'let',
                                    [[iw, i64, [load, i64, ['i64->ptr', act], 200]]],
                                    [
                                        'if',
                                        ['!=', iw, 0],
                                        [
                                            'let',
                                            [[word, i64, ['xor', iw, 3]]],
                                            [store, i64, ['i64->ptr', act], 200, 0],
                                            [store, i64, ['i64->ptr', act], 168, ['-', [load, i64, ['i64->ptr', act], 168], 1]],
                                            ['store-rel', i64, ['i64->ptr', mlk], 0, 0],
                                            ['if', ['==', ['and', word, 7], 0], [ret, ['i64->val', word]]],
                                            ['if', ['==', ['and', word, 7], 2], [ret, [call, "rt_acr_decode_local_down", word]]],
                                            [ret, ['if', ['==', word, 6], [true], ['i64->val', word]]]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', [load, i64, ['i64->ptr', act], 72], 0],
                                    [
                                        'let',
                                        [[w, i64, [load, i64, ['i64->ptr', ['+', tc, 122896]], 0]]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['!=', w, 0],
                                                ['<', [load, i64, ['i64->ptr', w], 120], 64],
                                                ['!=', ['load-acq', i64, ['i64->ptr', w], 80], 0]
                                            ],
                                            [
                                                'let',
                                                [[next, i64, [xchg, i64, ['i64->ptr', w], 80, 0]]],
                                                [
                                                    'if',
                                                    ['!=', next, 0],
                                                    [
                                                        'let',
                                                        [[nsp, i64, [load, i64, ['i64->ptr', next], 24]], [ntc, i64, [load, i64, ['i64->ptr', next], 32]]],
                                                        [
                                                            'if',
                                                            ['and', ['!=', nsp, 0], ['!=', ntc, 0]],
                                                            [
                                                                'let',
                                                                [[streak, i64, [load, i64, ['i64->ptr', w], 120]]],
                                                                [store, i64, ['i64->ptr', ['+', ntc, 122896]], 0, w],
                                                                ['store-rel', i64, ['i64->ptr', act], 16, 4],
                                                                [store, i64, ['i64->ptr', next], 16, 1],
                                                                [store, i64, ['i64->ptr', ['+', ntc, 122912]], 0, 0],
                                                                [store, i64, ['i64->ptr', ['+', ntc, 122928]], 0, 0],
                                                                [
                                                                    'if',
                                                                    ['==', ['load-acq', i64, ['i64->ptr', next], 192], 2],
                                                                    [store, i64, ['i64->ptr', ['+', ntc, 122880]], 0, 0]
                                                                ],
                                                                [store, i64, ['i64->ptr', w], 88, next],
                                                                [store, i64, ['i64->ptr', w], 96, act],
                                                                [store, i64, ['i64->ptr', w], 120, ['+', streak, 1]],
                                                                ['call-void', "rt_acr_ctx_switch", ['+', act, 24], nsp, ntc],
                                                                [
                                                                    'let*',
                                                                    [[tc2, i64, ['tc-load', base]], [w2, i64, [load, i64, ['i64->ptr', ['+', tc2, 122896]], 0]]],
                                                                    [
                                                                        'if',
                                                                        ['!=', w2, 0],
                                                                        [
                                                                            'let',
                                                                            [[prev, i64, [load, i64, ['i64->ptr', w2], 96]]],
                                                                            [
                                                                                'if',
                                                                                ['!=', prev, 0],
                                                                                [progn, [store, i64, ['i64->ptr', w2], 96, 0], ['store-rel', i64, ['i64->ptr', prev], 64, 0]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        'if',
                                                                        ['!=', ['load-acq', i64, ['i64->ptr', act], 192], 2],
                                                                        [
                                                                            'let',
                                                                            [[hw2, i64, [load, i64, ['i64->ptr', ['+', tc2, 122960]], 0]]],
                                                                            [
                                                                                'if',
                                                                                ['!=', hw2, 0],
                                                                                [
                                                                                    'let',
                                                                                    [[word2, i64, ['xor', hw2, 3]]],
                                                                                    ['store-rel', i64, ['i64->ptr', ['+', tc2, 122960]], 0, 0],
                                                                                    ['if', ['==', ['and', word2, 7], 0], [ret, ['i64->val', word2]]],
                                                                                    ['if', ['==', ['and', word2, 7], 2], [ret, [call, "rt_acr_decode_local_down", word2]]],
                                                                                    [ret, ['if', ['==', word2, 6], [true], ['i64->val', word2]]]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [tailcall, "rt_acr_recv_slow"]
                                                            ],
                                                            ['store-rel', i64, ['i64->ptr', w], 80, next]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['store-rel', i64, ['i64->ptr', mlk], 0, 0]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_acr_recv_slow"]
        ],
        [
            routine,
            "rt_acr_recv_timeout",
            [[ms, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wm, i64, ['val->i64', ms]]],
                ['if', ['!=', ['and', wm, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[st, val, ['tc-load', 'root-stash']]],
                    [
                        'if',
                        ['==', ['and', ['val->i64', st], 7], 1],
                        [
                            'let*',
                            [
                                [env, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 8]],
                                [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 16]]
                            ],
                            ['if', ['!=', ['and', ['val->i64', env], 7], 1], [tailcall, "rt_w2p_err_type_val"]],
                            ['tc-store', 'root-stash', tl],
                            [
                                'let*',
                                [
                                    [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', env], 1]], 8]],
                                    [ok_s, val, [call, "rt_b_string_to_symbol", [data, "acr_d_sym_ok"]]]
                                ],
                                [ret, [call, "rt_b_cons", ok_s, hd]]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [[m, i64, [sar, wm, 3]], [mc, i64, ['if', ['>', m, 4611686018427], 4611686018427, m]], [dl, i64, 0]],
                    [
                        'if',
                        ['>', m, 0],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122888]], 0], 0],
                            ['set!', dl, ['-', -2, ['*', mc, 1000000]]],
                            [
                                'let-mv',
                                [[mv0, val], [ok0, i64]],
                                [call, "rt_acr_recv_mbox_impl", 0],
                                ['if', ['!=', ok0, 0], [tailcall, "rt_acr_ok_cons", mv0]],
                                [
                                    'let',
                                    [[now, i64, [call, "rt_w1s_now_ns"]]],
                                    ['if', ['>=', now, 0], ['set!', dl, [call, "rt_acr_dl_after", now, ['*', mc, 1000000]]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let-mv',
                        [[mv, val], [ok, i64]],
                        [call, "rt_acr_recv_mbox_impl", dl],
                        ['if', ['==', ok, 0], [ret, [nil]]],
                        [tailcall, "rt_acr_ok_cons", mv]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_ok_cons",
            [[msg, val]],
            '->',
            [val],
            [
                'let',
                [[msg_keep, val, msg], [ok_w, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sym_ok"]], 0]]],
                [
                    'if',
                    ['==', ok_w, 0],
                    [
                        progn,
                        ['set!', ok_w, ['val->i64', [call, "rt_b_string_to_symbol", [data, "acr_d_sym_ok"]]]],
                        [
                            'if',
                            ['==', ['and', ok_w, 7], 3],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_sym_ok"]], 0, ok_w]
                        ]
                    ]
                ],
                [ret, [call, "rt_b_cons", ['i64->val', ok_w], msg_keep]]
            ]
        ],
        [
            routine,
            "rt_acr_recv_mbox_raw",
            [[dl, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wd, i64, ['val->i64', dl]]],
                ['if', ['!=', ['and', wd, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let-mv',
                    [[mv, val], [ok, i64]],
                    [call, "rt_acr_recv_mbox_impl", ['if', ['<', wd, 0], -1, [sar, wd, 3]]],
                    ['if', ['==', ok, 0], [ret, [nil]]],
                    [
                        'let',
                        [[mv_keep, val, mv], [ok_s, val, [call, "rt_b_string_to_symbol", [data, "acr_d_sym_ok"]]]],
                        [ret, [call, "rt_b_cons", ok_s, mv_keep]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_monitor",
            [[pid, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wp, i64, ['val->i64', pid]]],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_msg_not_pid"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                    ['call-void', "rt_w2p_enter_multicore"]
                ],
                [
                    'let*',
                    [
                        [tc0, i64, ['tc-load', base]],
                        [self_act0, i64, [load, i64, ['i64->ptr', ['+', tc0, 122888]], 0]],
                        [self_act, i64, ['if', ['!=', self_act0, 0], self_act0, [call, "rt_acr_current_actor"]]],
                        [raw_pid, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', pid], 5]], 8]],
                        [dst_node, i64, [shr, raw_pid, 32]],
                        [dst_local, i64, ['and', raw_pid, 4294967295]],
                        [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                    ],
                    [
                        'if',
                        ['or', ['==', dst_node, my_node], ['==', dst_node, 0]],
                        [
                            progn,
                            [
                                'let*',
                                [
                                    [cur_w, i64, [load, i64, ['i64->ptr', ['+', tc0, 122896]], 0]],
                                    [cached, i64, ['if', ['!=', cur_w, 0], [load, i64, ['i64->ptr', cur_w], 104], 0]],
                                    [
                                        cache_hit,
                                        b1,
                                        [
                                            'and',
                                            ['!=', cached, 0],
                                            ['==', [load, i64, ['i64->ptr', cur_w], 112], dst_local],
                                            ['!=', ['load-acq', i64, ['i64->ptr', cached], 88], 0]
                                        ]
                                    ],
                                    [target, i64, ['if', cache_hit, cached, [call, "rt_acr_tbl_lookup", dst_local]]]
                                ],
                                [
                                    'if',
                                    ['!=', target, 0],
                                    [
                                        'let',
                                        [[mlk, i64, ['+', target, 64]], [wid, i64, [load, i64, ['i64->ptr', self_act], 0]], [spill, i64, 0]],
                                        ['call-void', "rt_spin_lock", mlk],
                                        [
                                            'if',
                                            ['!=', ['load-acq', i64, ['i64->ptr', target], 88], 0],
                                            [
                                                'if',
                                                ['==', [load, i64, ['i64->ptr', target], 240], 0],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', target], 240, wid],
                                                    ['call-void', "rt_spin_unlock", mlk],
                                                    ['if', ['not', cache_hit], ['call-void', "rt_acr_desc_release", target]],
                                                    [ret, [true]]
                                                ],
                                                ['set!', spill, 1]
                                            ]
                                        ],
                                        ['call-void', "rt_spin_unlock", mlk],
                                        [
                                            'if',
                                            ['!=', spill, 0],
                                            [
                                                'let',
                                                [[mn, i64, [call, "rt_w2p_mon_alloc"]]],
                                                [
                                                    'if',
                                                    ['==', mn, 0],
                                                    [
                                                        progn,
                                                        ['if', ['not', cache_hit], ['call-void', "rt_acr_desc_release", target]],
                                                        ['call-void', "rt_gc_oom"],
                                                        [ret, [nil]]
                                                    ]
                                                ],
                                                ['call-void', "rt_spin_lock", mlk],
                                                [
                                                    'if',
                                                    ['!=', ['load-acq', i64, ['i64->ptr', target], 88], 0],
                                                    [
                                                        progn,
                                                        [store, i64, ['i64->ptr', mn], 0, wid],
                                                        [store, i64, ['i64->ptr', mn], 8, [load, i64, ['i64->ptr', target], 96]],
                                                        [store, i64, ['i64->ptr', target], 96, mn],
                                                        ['call-void', "rt_spin_unlock", mlk],
                                                        ['if', ['not', cache_hit], ['call-void', "rt_acr_desc_release", target]],
                                                        [ret, [true]]
                                                    ]
                                                ],
                                                ['call-void', "rt_spin_unlock", mlk],
                                                ['call-void', "rt_w2p_mon_free", mn]
                                            ]
                                        ],
                                        ['if', ['not', cache_hit], ['call-void', "rt_acr_desc_release", target]]
                                    ]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [pid_keep, val, pid],
                                    [np, val, [call, "rt_b_string_to_symbol", [data, "acr_d_sym_noproc"]]],
                                    [dn, val, [call, "rt_b_string_to_symbol", [data, "acr_d_sym_down"]]],
                                    [tail1, val, [call, "rt_b_cons", np, [nil]]],
                                    [tail2, val, [call, "rt_b_cons", pid_keep, tail1]],
                                    [msg_val, val, [call, "rt_b_cons", dn, tail2]],
                                    [enc, i64, [call, "rt_wire_encode", msg_val, 0]]
                                ],
                                [
                                    'if',
                                    ['<=', [call, "rt_acr_deliver_msg", self_act, enc, 0], 0],
                                    ['call-void', "rt_w2p_msg_free", enc]
                                ],
                                [ret, [true]]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [my_lid, i64, ['and', [load, i64, ['i64->ptr', self_act], 0], 4294967295]],
                            [ref, i64, [xadd, i64, ['i64->ptr', ['sym-addr', "acr_rmon_next_ref"]], 0, 1]],
                            [peer, i64, [call, "rt_w2p_peer_lookup", dst_node]]
                        ],
                        [
                            'if',
                            ['or', ['==', peer, 0], ['<', ['load-acq', i64, ['i64->ptr', peer], 8], 0]],
                            [
                                progn,
                                ['call-void', "rt_acr_deliver_rmon_down", self_act, ref, raw_pid, 3],
                                [ret, ['fix-word', [shl, ref, 3]]]
                            ]
                        ],
                        ['call-void', "rt_acr_reactor_ensure"],
                        [
                            'let',
                            [[rc, i64, [call, "rt_acr_node_send_mon_req", raw_pid, dst_node, peer, my_node, my_lid, ref]]],
                            ['if', ['<', rc, 0], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                            ['if', ['==', rc, 0], ['call-void', "rt_acr_deliver_rmon_down", self_act, ref, raw_pid, 3]]
                        ],
                        [ret, ['fix-word', [shl, ref, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_lib_shutdown",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_inited"]], 0], 0], [ret, -1]],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret, -1]],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_ctrl_inited"]], 0], 0], [ret, -1]],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_dio_inited"]], 0], 0], [ret, -1]],
            [
                'if',
                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_dio_fast_inited"]], 0], 0],
                [ret, -1]
            ],
            [
                'if',
                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0], 0],
                [ret, -1]
            ],
            [
                'let',
                [[bk, i64, ['sym-addr', "rt_peer_buckets"]], [b, i64, 0]],
                [
                    while,
                    ['<', b, 256],
                    ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['+', bk, [shl, b, 3]]], 0], 0], [ret, -1]],
                    ['set!', b, ['+', b, 1]]
                ]
            ],
            [tailcall, "rt_lib_shutdown"]
        ]
    ].

%% Return the complete list of trusted Alien-S v2 (data ...) and (routine ...) forms for the ACR runtime.
xa_acr_rt_forms() ->
    xa_acr_rt_concat(
        [
            xa_acr_rt_data_forms(),
            xa_acr_links_data_forms(),
            xa_acr_rt_core_routines(),
            xa_acr_rt_sched_routines(),
            xa_acr_rt_abi_routines(),
            xa_acr_links_routines()
        ]
    ).

%% Return the exact signature allowlist matching every (routine ...) in xa-acr-rt-forms.
xa_acr_rt_expected_sigs() ->
    xa_append_fast(
        [
            ["rt_acr_parse_env_u64", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_parse_sim_seed", nil, ["i64"]],
            ["rt_acr_sim_rand", nil, ["i64"]],
            ["rt_acr_scrub_qwords", ["i64", "i64"], nil],
            ["rt_acr_scrub_tc", ["i64"], nil],
            ["rt_acr_tc_ffi_release", ["i64"], nil],
            ["rt_acr_slab_cold_push_locked", ["i64"], nil],
            ["rt_acr_slab_cold_pop_locked", nil, ["i64"]],
            ["rt_acr_alloc_actor_region", nil, ["i64", "i64", "i64", "i64"]],
            ["rt_acr_free_actor_region", ["i64", "i64", "i64", "i64", "i64"], nil],
            ["rt_acr_slab_warm_add_locked", ["i64"], nil],
            ["rt_acr_slab_detach_excess", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_slab_reclaim_yield", ["i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_slab_reclaim_idle", ["i64", "i64", "i64"], nil],
            ["rt_acr_tc_get", nil, ["i64"]],
            ["rt_acr_tc_alloc", nil, ["i64"]],
            ["rt_acr_madvise_pages", ["i64", "i64", "i64"], nil],
            ["rt_acr_madvise_inward", ["i64", "i64"], nil],
            ["rt_acr_tc_drop_cold_pages", ["i64"], nil],
            ["rt_acr_tc_put", ["i64"], nil],
            ["rt_acr_tc_fresh", nil, ["i64"]],
            ["rt_acr_fn_needs_tc", ["val"], ["i64"]],
            ["rt_acr_tc_clean", ["i64"], ["i64"]],
            ["rt_acr_tc_snapshot", ["i64", "i64", "i64"], nil],
            ["rt_acr_cblk_alloc", ["i64"], ["i64"]],
            ["rt_acr_cblk_shrink", ["i64", "i64"], nil],
            ["rt_acr_cblk_free", ["i64"], nil],
            ["rt_acr_nz_range", ["i64", "i64"], ["i64"]],
            ["rt_acr_snap_nnz", ["i64"], ["i64"]],
            ["rt_acr_spk_pack", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_spk_unpack", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_snap_sparse", ["i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_stk_detach", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_snap_word", ["i64", "i64"], ["i64"]],
            ["rt_acr_stk_drop", ["i64"], nil],
            ["rt_acr_stk_attach", ["i64"], ["i64"]],
            ["rt_acr_glob_pop", ["i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_sarg_try_inline", ["val"], ["i64", "i64", "i64"]],
            ["rt_acr_sarg_compact", ["i64"], ["i64"]],
            ["rt_acr_sarg_free", ["i64"], nil],
            ["rt_acr_mag_slot", ["i64"], ["i64"]],
            ["rt_acr_mag_pop", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_mag_push", ["i64", "i64", "i64", "i64", "i64", "i64"], nil],
            ["rt_acr_desc_alloc", nil, ["i64"]],
            ["rt_acr_desc_recycle", ["i64"], nil],
            ["rt_acr_tbl_ensure", nil, ["i64"]],
            ["rt_acr_tbl_insert", ["i64"], nil],
            ["rt_acr_tbl_lookup", ["i64"], ["i64"]],
            ["rt_acr_tbl_unlink", ["i64"], nil],
            ["rt_acr_theap_up", ["i64", "i64", "i64", "i64"], nil],
            ["rt_acr_theap_down", ["i64", "i64", "i64", "i64"], nil],
            ["rt_acr_theap_delete", ["i64", "i64"], nil],
            ["rt_acr_timer_insert_locked", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_timer_update_locked", ["i64", "i64", "i64"], nil],
            ["rt_acr_timer_remove_locked", ["i64", "i64"], nil],
            ["rt_acr_runq_push_locked", ["i64", "i64"], nil],
            ["rt_acr_runq_dec_locked", ["i64", "i64"], nil],
            ["rt_acr_pop_ready", ["i64"], ["i64"]],
            ["rt_acr_wake_sleeping_peer", ["i64"], nil],
            ["rt_acr_wake_sleeping_peer_io", ["i64"], nil],
            ["rt_acr_signal_sleeping_peer", ["i64"], nil],
            ["rt_acr_peer_runnext_locked", ["i64"], ["i64"]],
            ["rt_acr_rn_tag", ["i64"], ["i64"]],
            ["rt_acr_try_steal", ["i64"], ["i64"]],
            ["rt_acr_no_thp_main", nil, nil],
            ["rt_acr_ensure_main", nil, ["i64"]],
            ["rt_acr_current_actor", nil, ["i64"]],
            ["rt_acr_claim_worker_wake_ex", ["i64"], ["i64"]],
            ["rt_acr_claim_worker_wake", ["i64"], ["i64"]],
            ["rt_acr_reactor_shard_has_waiters", ["i64"], ["i64"]],
            ["rt_acr_reactor_kick_worker", ["i64"], nil],
            ["rt_acr_signal_worker", ["i64", "i64"], nil],
            ["rt_acr_wake_local_io", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_wake_batch_on_worker", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_pool_pop", ["i64", "i64"], ["i64", "i64", "i64", "i64"]],
            ["rt_acr_init_tc", ["i64", "i64", "i64", "i64"], ["i64"]],
            ["rt_acr_deliver_msg", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_finish_handoff", nil, nil],
            ["rt_acr_try_recv_handoff", ["i64"], ["i64"]],
            ["rt_acr_decode_local_down", ["i64"], ["val"]],
            ["rt_acr_deliver_local_down", ["i64", "i64", "i64", "i64"], nil],
            ["rt_acr_reap_actor", ["i64", "i64", "i64"], nil],
            ["rt_acr_slot_oom", ["i64", "i64"], nil],
            ["rt_acr_worker_entry", ["i64"], nil],
            ["rt_acr_sim_release", nil, nil],
            ["rt_acr_park_wait_io", ["i64"], nil],
            ["rt_acr_wake_from_io", ["i64"], nil],
            ["rt_acr_probe_fsgsbase", nil, ["i64"]],
            ["rt_acr_probe_pagesz", nil, ["i64"]],
            ["rt_acr_ensure_sched", nil, nil],
            ["rt_acr_reclaim_heap_keep_rb", ["i64"], nil],
            ["rt_acr_actor_catch", ["val"], nil],
            ["rt_acr_apply_list_entry", nil, ["val"]],
            ["rt_acr_actor_entry", nil, nil],
            ["rt_acr_actor_finish", ["i64"], nil],
            ["rt_acr_poll_slow", nil, nil],
            ["rt_acr_park_evac", nil, nil],
            ["rt_acr_park_restore", nil, nil],
            ["rt_acr_clock_now", ["i64"], ["i64"]],
            ["rt_acr_dl_after", ["i64", "i64"], ["i64"]],
            ["rt_acr_park_timer_locked", ["i64", "i64", "i64"], ["i64"]],
            ["rt_acr_park_key", ["i64"], ["i64"]],
            ["rt_acr_arm_pending_locked", ["i64", "i64", "i64", "i64"], ["i64", "i64"]],
            ["rt_acr_recv_mbox_impl", ["i64"], ["val", "i64"]],
            ["rt_acr_self", nil, ["val"]],
            ["rt_acr_spawn", ["val", "val"], ["val"]],
            ["rt_acr_send", ["val", "val"], ["val"]],
            ["rt_acr_mv_detach", ["val"], ["i64"]],
            ["rt_acr_mv_drop", ["i64"], nil],
            ["rt_acr_mv_pin_ok", ["i64"], ["i64"]],
            ["rt_acr_mv_old_bump", ["i64"], ["i64"]],
            ["rt_acr_mv_adopt", ["i64"], ["val"]],
            ["rt_acr_send_move", ["val", "val"], ["val"]],
            ["rt_acr_recv_vec_kind", ["val", "i64"], ["val"]],
            ["rt_acr_recv_i64_vec", ["val"], ["val"]],
            ["rt_acr_recv_f64_vec", ["val"], ["val"]],
            ["rt_acr_recv_slow", nil, ["val"]],
            ["rt_acr_recv", nil, ["val"]],
            ["rt_acr_recv_timeout", ["val"], ["val"]],
            ["rt_acr_ok_cons", ["val"], ["val"]],
            ["rt_acr_recv_mbox_raw", ["val"], ["val"]],
            ["rt_acr_monitor", ["val"], ["val"]],
            ["rt_acr_lib_shutdown", nil, ["i64"]]
        ],
        xa_acr_links_expected_sigs()
    ).

%% Construct the checked 9-tuple runtime manifest for the ACR M:N green-actor runtime.
xa_acr_rt_manifest() ->
    xa_acr_mk_manifest(
        "xa_acr_runtime",
        xa_acr_rt_forms(),
        xa_acr_rt_expected_sigs(),
        nil,
        xa_acr_rt_asm_ir(),
        xa_acr_rt_asm_roots(),
        xa_acr_rt_data_ir(),
        xa_acr_rt_data_labels(),
        xa_acr_rt_reloc_targets()
    ).

%% Extend fn-lbl-map with first-class ACR builtin closure mappings (__acr_b_*).
xa_acr_rt_bclo_fn_lbls(FnLblMap) ->
    _Th1 = FnLblMap,
    _Th2 = xa_sb_put("__acr_b_self", ["rt_acr_self", "rt_acr_clo_self", 0], _Th1),
    _Th3 = xa_sb_put("__acr_b_spawn", ["rt_acr_spawn", "rt_acr_clo_spawn", 2], _Th2),
    _Th4 = xa_sb_put("__acr_b_send", ["rt_acr_send", "rt_acr_clo_send", 2], _Th3),
    _Th5 = xa_sb_put("__acr_b_recv", ["rt_acr_recv", "rt_acr_clo_recv", 0], _Th4),
    _Th6 = xa_sb_put("__acr_b_recv_timeout", ["rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1], _Th5),
    _Th7 = xa_sb_put("__acr_b_recv_mbox_raw", ["rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1], _Th6),
    xa_sb_put("__acr_b_monitor", ["rt_acr_monitor", "rt_acr_clo_monitor", 1], _Th7).

%% Verify ACR runtime manifest validation, bclo map entries, live Alien-S v2 lowering,
%% handwritten ASM root signature checking, and stock privileged AIR verification.
xa_acr_selftest_runtime() ->
    Man = xa_acr_rt_manifest(),
    Vr = xa_acr_validate_manifest(Man),
    case (not al_truthy(xa_acr_ok_p(Vr))) of
        true -> error(("acr-runtime-selftest: manifest validation failed: " ++ al_cdr(Vr)));
        false ->
            Vv = al_cdr(Vr),
            OptData = al_nth(0, Vv),
            OptRforms = al_nth(1, Vv),
            OptSigs = al_nth(2, Vv),
            Bmap = xa_acr_rt_bclo_fn_lbls(#{}),
            BSelf = xa_sb_get("__acr_b_self", Bmap),
            BSpawn = xa_sb_get("__acr_b_spawn", Bmap),
            BMon = xa_sb_get("__acr_b_monitor", Bmap),
            case (not ((al_cdr(BSelf) =:= ["rt_acr_self", "rt_acr_clo_self", 0]) andalso
                (al_cdr(BSpawn) =:= ["rt_acr_spawn", "rt_acr_clo_spawn", 2]) andalso
                (al_cdr(BMon) =:= ["rt_acr_monitor", "rt_acr_clo_monitor", 1]) andalso
                al_null(xa_acr_rt_stock_asm_refs()))) of
                true -> error("acr-runtime-selftest: bclo-fn-lbls or stock-asm-refs mismatch");
                false ->
                    StockRaw = xa_air_rt_full_raw_and_lbl_map(),
                    MergedSigs = begin
                        _Th1 = xa_acr_merge_map(OptSigs, al_nth(2, StockRaw)),
                        _Th2 = xa_sb_put("rt_acr_reactor_ensure", nil, _Th1),
                        _Th3 = xa_sb_put("rt_acr_reactor_poll_shard", nil, _Th2),
                        _Th4 = xa_sb_put("rt_acr_reactor_steal_poll_peers", nil, _Th3),
                        _Th5 = xa_sb_put("rt_acr_node_send_remote", ["val"], _Th4),
                        _Th6 = xa_sb_put("rt_acr_node_send_mon_req", ["i64"], _Th5),
                        _Th7 = xa_sb_put("rt_acr_node_send_down_async", nil, _Th6),
                        xa_sb_put("rt_acr_node_send_demon_async", nil, _Th7)
                    end,
                    OptFns0 = xa_air_rt_lower_routines(OptRforms, "x86-64", MergedSigs),
                    OptFns = xa_air_l_fix_effects_opts(OptFns0, true),
                    AsmOk = xa_acr_check_asm_calls(OptFns, xa_acr_man_asm_roots(Man)),
                    OptLmod = xa_air_mk_mod(xa_acr_man_name(Man), OptData, OptFns, ["privileged"]),
                    Ver = xa_air_verify_mod_opts(OptLmod, true),
                    case al_null(al_nth(0, Ver)) of
                        true -> error(("acr-runtime-selftest: AIR verify failed: " ++ xa_be_x64_join_errs(al_nth(1, Ver))));
                        false -> ("acr-runtime-selftest ok (" ++ al_str(xa_list_len(OptFns)) ++ " routines, " ++ al_str(xa_list_len(xa_acr_man_asm_roots(Man))) ++ " asm roots, " ++ al_str(xa_list_len(xa_acr_man_data_labels(Man))) ++ " data labels, AIR verified)")
                    end
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

