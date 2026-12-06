% [Alien pure view (erlang) | 42 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_reactor_data_ir/0, xa_acr_reactor_data_labels/0, xa_acr_uring_data_ir/0, xa_acr_uring_data_labels/0, xa_acr_uring_split_data/1, xa_acr_reactor_reloc_targets/0, xa_acr_reactor_x64_asm_ir/0, xa_acr_reactor_a64_asm_ir/0, xa_acr_android_blocked_stub_p/1, xa_acr_reactor_x64_asm_ir_android/0, xa_acr_reactor_a64_asm_ir_android/0, xa_acr_reactor_asm_roots/0, xa_acr_reactor_apple_expected_sigs/0, xa_acr_reactor_apple_forms_for/1, xa_acr_reactor_apple_sigs_for/1, xa_acr_reactor_forms/0, xa_acr_reactor_expected_sigs/0, xa_acr_reactor_bclo_fn_lbls/1, xa_acr_reactor_manifest_for/1, xa_acr_reactor_manifest/0, xa_acr_selftest_reactor/0]).

%% Tail-recursively reverse-prepend elements of rxs onto acc.
% local
xa_acr_reactor_rev_prepend(Rxs, Acc) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Acc;
        false -> xa_acr_reactor_rev_prepend(al_cdr(Rxs), al_cons(al_car(Rxs), Acc))
    end.

%% Tail-recursively fold a list of form groups into a single reversed accumulator.
% local
xa_acr_reactor_concat_rev(Groups, Acc) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> Acc;
        false -> xa_acr_reactor_concat_rev(al_cdr(Groups), xa_acr_reactor_rev_prepend(al_car(Groups), Acc))
    end.

%% Flatten a list of Alien-S v2 form groups preserving declaration order.
% local
xa_acr_reactor_concat(Groups) ->
    lists:reverse(xa_acr_reactor_concat_rev(Groups, nil)).

%% Emit forward normalized static .data IR for reactor state, 8 unix-* closures, and 2 node closures.
xa_acr_reactor_data_ir() ->
    lists:reverse(begin
    _Th1 = xa_asm(
        nil,
        align8(),
        label("acr_reactor_inited"),
        quad_data(0),
        label("acr_reactor_init_lock"),
        quad_data(0),
        label("acr_reactor_nshards"),
        quad_data(0),
        label("acr_reactor_shard_base"),
        quad_data(0),
        label("acr_reactor_fdst"),
        quad_data(0),
        label("acr_reactor_rspin"),
        quad_data(0),
        label("acr_reactor_k2n"),
        quad_data(0),
        label("acr_reactor_no_pwait2"),
        quad_data(0),
        label("acr_reactor_home_rr"),
        quad_data(0),
        label("acr_tcp_fd_lock"),
        quad_data(0),
        label("acr_tcp_fd_locks"),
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
        label("acr_tcp_fd_tbl"),
        quad_data(0),
        label("acr_node_listen_claimed"),
        quad_data(0),
        label("acr_ctrl_inited"),
        quad_data(0),
        label("acr_ctrl_init_lock"),
        quad_data(0),
        label("acr_ctrl_q_lock"),
        quad_data(0),
        label("acr_ctrl_q_head"),
        quad_data(0),
        label("acr_ctrl_q_tail"),
        quad_data(0),
        label("acr_ctrl_q_futex"),
        quad_data(0),
        label("acr_ctrl_q_len"),
        quad_data(0),
        label("acr_ctrl_fl_lock"),
        quad_data(0),
        label("acr_ctrl_fl_head"),
        quad_data(0)
    ),
    _Th2 = xa_rt_data_bclo("rt_acr_clo_unix_listen", "rt_acr_unix_listen", 1, _Th1),
    _Th3 = xa_rt_data_bclo("rt_acr_clo_unix_connect", "rt_acr_unix_connect", 1, _Th2),
    _Th4 = xa_rt_data_bclo("rt_acr_clo_unix_accept", "rt_acr_unix_accept", 1, _Th3),
    _Th5 = xa_rt_data_bclo("rt_acr_clo_unix_read_line", "rt_acr_unix_read_line", 1, _Th4),
    _Th6 = xa_rt_data_bclo("rt_acr_clo_unix_read_line_bounded", "rt_acr_unix_read_line_bounded", 3, _Th5),
    _Th7 = xa_rt_data_bclo("rt_acr_clo_unix_write", "rt_acr_unix_write", 2, _Th6),
    _Th8 = xa_rt_data_bclo("rt_acr_clo_unix_write_bounded", "rt_acr_unix_write_bounded", 3, _Th7),
    _Th9 = xa_rt_data_bclo("rt_acr_clo_unix_close", "rt_acr_unix_close", 1, _Th8),
    _Th10 = xa_rt_data_bclo("rt_acr_clo_node_listen", "rt_acr_node_listen", 2, _Th9),
    xa_rt_data_bclo("rt_acr_clo_node_connect", "rt_acr_node_connect", 3, _Th10)
end).

%% Return the exact list of static .data labels defined by xa-acr-reactor-data-ir.
xa_acr_reactor_data_labels() ->
    [
        "acr_reactor_inited",
        "acr_reactor_init_lock",
        "acr_reactor_nshards",
        "acr_reactor_shard_base",
        "acr_reactor_fdst",
        "acr_reactor_rspin",
        "acr_reactor_k2n",
        "acr_reactor_no_pwait2",
        "acr_reactor_home_rr",
        "acr_tcp_fd_lock",
        "acr_tcp_fd_locks",
        "acr_tcp_fd_tbl",
        "acr_node_listen_claimed",
        "acr_ctrl_inited",
        "acr_ctrl_init_lock",
        "acr_ctrl_q_lock",
        "acr_ctrl_q_head",
        "acr_ctrl_q_tail",
        "acr_ctrl_q_futex",
        "acr_ctrl_q_len",
        "acr_ctrl_fl_lock",
        "acr_ctrl_fl_head",
        "rt_acr_clo_unix_listen",
        "rt_acr_clo_unix_connect",
        "rt_acr_clo_unix_accept",
        "rt_acr_clo_unix_read_line",
        "rt_acr_clo_unix_read_line_bounded",
        "rt_acr_clo_unix_write",
        "rt_acr_clo_unix_write_bounded",
        "rt_acr_clo_unix_close",
        "rt_acr_clo_node_listen",
        "rt_acr_clo_node_connect"
    ].

%% Append uring-only state after the existing runtime data to preserve hot epoll offsets.
xa_acr_uring_data_ir() ->
    lists:reverse(xa_asm(nil, label("acr_uring_eexist"), quad_data(0))).

%% Declare the trailing uring-only data for manifest validation.
xa_acr_uring_data_labels() ->
    ["acr_uring_eexist"].

%% Split the uring-only suffix from the normalized manifest so emitters can place it
%% after user data without shifting any pre-existing .data symbol.
xa_acr_uring_split_data(Xs) ->
    Rev = lists:reverse(Xs),
    TailIr = xa_norm_insts(xa_acr_uring_data_ir()),
    case ((is_list(Rev) andalso Rev =/= []) andalso
        al_pairp(al_cdr(Rev)) andalso
        (al_car(Rev) =:= al_car(al_cdr(TailIr))) andalso
        (al_car(al_cdr(Rev)) =:= al_car(TailIr))) of
        true -> [lists:reverse(al_cdr(al_cdr(Rev))) | al_cons([xa_op_id("align8")], TailIr)];
        false -> error("acr-compile: missing uring data suffix")
    end.

%% Return the exact quad-label relocation targets referenced by xa-acr-reactor-data-ir.
xa_acr_reactor_reloc_targets() ->
    [
        "rt_acr_unix_listen",
        "rt_acr_unix_connect",
        "rt_acr_unix_accept",
        "rt_acr_unix_read_line",
        "rt_acr_unix_read_line_bounded",
        "rt_acr_unix_write",
        "rt_acr_unix_write_bounded",
        "rt_acr_unix_close",
        "rt_acr_node_listen",
        "rt_acr_node_connect"
    ].

%% Emit forward normalized x86-64 ASM IR for raw Linux epoll/eventfd2/getsockname/sendmsg syscalls.
%% Linux x86-64 numbers: epoll_create1=291, epoll_ctl=233, epoll_pwait=281, eventfd2=290, getsockname=51,
%% sendmsg=46, sendfile=40, splice=275, io_uring setup/enter/register=425/426/427, epoll_pwait2=441.
%% SysV 4th arg is rcx (reg 1); Linux syscall ABI expects 4th arg in r10 (reg 10), 5th in r8, 6th in r9.
xa_acr_reactor_x64_asm_ir() ->
    lists:reverse(xa_asm(
    nil,
    label("rt_acr_sys_epoll_create1"),
    mov_ri(0, 291),
    syscall(),
    ret(),
    label("rt_acr_sys_epoll_ctl"),
    mov_rr(10, 1),
    mov_ri(0, 233),
    syscall(),
    ret(),
    label("rt_acr_sys_epoll_pwait"),
    mov_rr(10, 1),
    mov_ri(0, 281),
    syscall(),
    ret(),
    label("rt_acr_sys_eventfd2"),
    mov_ri(0, 290),
    syscall(),
    ret(),
    label("rt_acr_sys_getsockname"),
    mov_ri(0, 51),
    syscall(),
    ret(),
    label("rt_acr_sys_sendmsg"),
    mov_ri(0, 46),
    syscall(),
    ret(),
    label("rt_acr_sys_sendfile"),
    mov_rr(10, 1),
    mov_ri(0, 40),
    syscall(),
    ret(),
    label("rt_acr_sys_splice"),
    mov_rr(10, 1),
    mov_ri(0, 275),
    syscall(),
    ret(),
    label("rt_acr_sys_io_uring_setup"),
    mov_ri(0, 425),
    syscall(),
    ret(),
    label("rt_acr_sys_io_uring_enter"),
    mov_rr(10, 1),
    mov_ri(0, 426),
    syscall(),
    ret(),
    label("rt_acr_sys_io_uring_register"),
    mov_rr(10, 1),
    mov_ri(0, 427),
    syscall(),
    ret(),
    label("rt_acr_sys_epoll_pwait2"),
    mov_rr(10, 1),
    mov_ri(0, 441),
    syscall(),
    ret()
)).

%% Emit forward AArch64 ASM IR for raw Linux epoll/eventfd2/getsockname/sendmsg syscalls.
%% Linux AArch64 numbers: epoll_create1=20, epoll_ctl=21, epoll_pwait=22, eventfd2=19, getsockname=204,
%% sendmsg=211, sendfile=71, splice=76, io_uring setup/enter/register=425/426/427, epoll_pwait2=441.
%% On AArch64 Linux syscall ABI, arguments 0..5 are already in x0..x5.
xa_acr_reactor_a64_asm_ir() ->
    [
        [lbl, "rt_acr_sys_epoll_create1"],
        [movz, 8, 20, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_epoll_ctl"],
        [movz, 8, 21, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_epoll_pwait"],
        [movz, 8, 22, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_eventfd2"],
        [movz, 8, 19, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_getsockname"],
        [movz, 8, 204, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_sendmsg"],
        [movz, 8, 211, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_sendfile"],
        [movz, 8, 71, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_splice"],
        [movz, 8, 76, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_io_uring_setup"],
        [movz, 8, 425, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_io_uring_enter"],
        [movz, 8, 426, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_io_uring_register"],
        [movz, 8, 427, 0],
        [svc, 0],
        [ret],
        [lbl, "rt_acr_sys_epoll_pwait2"],
        [movz, 8, 441, 0],
        [svc, 0],
        [ret]
    ].

%% True for the raw syscall stubs Android app seccomp policy kills with SIGSYS (io_uring setup/enter/register on every
%% release, epoll_pwait2 before Android 15); Android objects replace their bodies with an -ENOSYS return.
xa_acr_android_blocked_stub_p(Lbl) ->
    ((Lbl =:= "rt_acr_sys_io_uring_setup") orelse
        (Lbl =:= "rt_acr_sys_io_uring_enter") orelse
        (Lbl =:= "rt_acr_sys_io_uring_register") orelse
        (Lbl =:= "rt_acr_sys_epoll_pwait2")).

%% Drop normalized x86-64 IR up to and including the next ret (op 21).
% local
xa_acr_x64_drop_to_ret(Ir) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Ir)) =:= 21) of
            true -> al_cdr(Ir);
            false -> xa_acr_x64_drop_to_ret(al_cdr(Ir))
        end
    end.

%% Rewrite Android-blocked x86-64 stubs in normalized IR to `mov rax, -38; ret` (zero blocked syscall instructions).
% local
xa_acr_x64_android_stub_loop(Ir, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((al_car(al_car(Ir)) =:= 0) andalso
            al_truthy(xa_acr_android_blocked_stub_p(al_nth(1, al_car(Ir))))) of
            true -> xa_acr_x64_android_stub_loop(
                xa_acr_x64_drop_to_ret(al_cdr(Ir)),
                [[21] | [[4, 0, -38] | al_cons(al_car(Ir), Acc)]]
            );
            false -> xa_acr_x64_android_stub_loop(al_cdr(Ir), al_cons(al_car(Ir), Acc))
        end
    end.

%% x86-64 reactor syscall stubs for x86-64 Android: io_uring and epoll_pwait2 return -ENOSYS without a syscall.
xa_acr_reactor_x64_asm_ir_android() ->
    xa_acr_x64_android_stub_loop(xa_acr_reactor_x64_asm_ir(), nil).

%% Drop AArch64 ASM IR up to and including the next (ret).
% local
xa_acr_a64_drop_to_ret(Ir) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_car(Ir) =:= [ret]) of
            true -> al_cdr(Ir);
            false -> xa_acr_a64_drop_to_ret(al_cdr(Ir))
        end
    end.

%% Rewrite Android-blocked AArch64 stubs to `movn x0, #37; ret` (-ENOSYS, zero blocked svc instructions).
% local
xa_acr_a64_android_stub_loop(Ir, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((al_car(al_car(Ir)) =:= lbl) andalso
            al_truthy(xa_acr_android_blocked_stub_p(al_nth(1, al_car(Ir))))) of
            true -> xa_acr_a64_android_stub_loop(
                xa_acr_a64_drop_to_ret(al_cdr(Ir)),
                [[ret] | [[movn, 0, 37, 0] | al_cons(al_car(Ir), Acc)]]
            );
            false -> xa_acr_a64_android_stub_loop(al_cdr(Ir), al_cons(al_car(Ir), Acc))
        end
    end.

%% AArch64 reactor syscall stubs for aarch64-linux-android: io_uring and epoll_pwait2 return -ENOSYS without an svc.
xa_acr_reactor_a64_asm_ir_android() ->
    xa_acr_a64_android_stub_loop(xa_acr_reactor_a64_asm_ir(), nil).

%% Declare handwritten ASM root signatures checked by xa-acr-c-check-asm-calls.
xa_acr_reactor_asm_roots() ->
    [
        ["rt_acr_sys_epoll_create1", ["i64"], ["i64"]],
        ["rt_acr_sys_epoll_ctl", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_epoll_pwait", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_eventfd2", ["i64", "i64"], ["i64"]],
        ["rt_acr_sys_getsockname", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_sendmsg", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_sendfile", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_splice", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_io_uring_setup", ["i64", "i64"], ["i64"]],
        ["rt_acr_sys_io_uring_enter", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_io_uring_register", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_epoll_pwait2", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]]
    ].

%% Return static AIR (data ...) forms for reactor empty string, localhost, and fatal error message.
% local
xa_acr_reactor_data_forms() ->
    [
        [data, "acr_d_reactor_empty", "string", ""],
        [data, "acr_d_reactor_localhost", "raw", "localhost"],
        [data, "acr_d_msg_reactor_init_err", "string", "ACR epoll reactor initialization error\n"],
        [data, "acr_d_env_reactors", "raw", "ALIEN_ACR_REACTORS="],
        [data, "acr_d_env_rspin", "raw", "ALIEN_ACR_REACTOR_SPIN="],
        [data, "acr_d_env_uring", "raw", "ALIEN_ACR_IO_URING="],
        [data, "acr_d_env_uring_defer", "raw", "ALIEN_ACR_IO_URING_DEFER="],
        [data, "acr_d_env_uring_test_gen", "raw", "ALIEN_ACR_TEST_URING_GEN="],
        [data, "acr_d_env_uring_test_fail", "raw", "ALIEN_ACR_TEST_URING_FAIL_AFTER="],
        [data, "acr_d_r_env_workers", "raw", "ALIEN_ACR_WORKERS="]
    ].

%% Return the optional ring backends: dedicated oneshot or worker-integrated multishot.
%% Inline ring metadata: +168 SQ flags pointer, +176 bridge (0 new, 1 armed, 2 ready), +184 watch list,
%% +192/+200/+208 ADD/MORE/forget counters, +216 retirement requested, +224 queue tail block,
%% +232 enabled, +240 setup flags, +248 foreign forgets, +256 undrained cancels, +264 live kernel polls,
%% +272 spin credit, +288/+296 cancel tickets taken/drained, +304 stalled-owner mark (drained ticket + 1),
%% +312 close drain requested, +384 first queue block.
% local
xa_acr_reactor_uring_routines() ->
    [
        [
            routine,
            "rt_acr_uring_dispose",
            [[r, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [sq, i64, [load, i64, ['i64->ptr', r], 8]],
                    [cq, i64, [load, i64, ['i64->ptr', r], 16]],
                    [es, i64, [load, i64, ['i64->ptr', r], 24]]
                ],
                ['if', ['!=', es, 0], ['sys-void', munmap, es, [load, i64, ['i64->ptr', r], 48]]],
                [
                    'if',
                    ['and', ['!=', cq, 0], ['!=', cq, sq]],
                    ['sys-void', munmap, cq, [load, i64, ['i64->ptr', r], 40]]
                ],
                ['if', ['!=', sq, 0], ['sys-void', munmap, sq, [load, i64, ['i64->ptr', r], 32]]],
                ['sys-void', close, [load, i64, ['i64->ptr', r], 0]],
                ['call-void', "rt_acr_uring_clear_queue", r],
                ['sys-void', munmap, r, 4096]
            ]
        ],
        [
            routine,
            "rt_acr_uring_open",
            [[multi, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [
                        test_gen,
                        i64,
                        [
                            call,
                            "rt_acr_parse_env_u64",
                            ['val->i64', [data, "acr_d_env_uring_test_gen"]],
                            25,
                            0,
                            0,
                            2147483646
                        ]
                    ],
                    [
                        test_fail,
                        i64,
                        [
                            call,
                            "rt_acr_parse_env_u64",
                            ['val->i64', [data, "acr_d_env_uring_test_fail"]],
                            32,
                            0,
                            0,
                            2147483646
                        ]
                    ],
                    [p, i64, ['ptr->i64', [alloca, 120]]],
                    [probe, i64, ['ptr->i64', [alloca, 136]]],
                    [ops, i64, ['if', ['!=', multi, 0], 15, 8]],
                    [i, i64, 0]
                ],
                [while, ['<', i, 120], [store, i64, ['i64->ptr', p], i, 0], ['set!', i, ['+', i, 8]]],
                ['if', ['!=', mode, 0], [store, i32, ['i64->ptr', p], 8, [trunc, i32, ['or', mode, 64]]]],
                [
                    'let*',
                    [
                        [fd, i64, [call, "rt_acr_sys_io_uring_setup", 256, p]],
                        [feat, i64, [zext, i64, [load, i32, ['i64->ptr', p], 20]]]
                    ],
                    ['if', ['<', fd, 0], [ret, 0]],
                    ['set!', i, 0],
                    [
                        while,
                        ['<', i, ['+', 16, [shl, ops, 3]]],
                        [store, i64, ['i64->ptr', probe], i, 0],
                        ['set!', i, ['+', i, 8]]
                    ],
                    [
                        'let*',
                        [[cancel, i64, ['-', ops, 1]], [off, i64, ['+', 16, [shl, cancel, 3]]]],
                        [
                            'if',
                            [
                                'or',
                                ['!=', ['and', feat, 258], 258],
                                ['<', [call, "rt_acr_sys_io_uring_register", fd, 8, probe, ops], 0],
                                ['<', [zext, i64, [load, i8, ['i64->ptr', probe], 1]], ops],
                                ['!=', [zext, i64, [load, i8, ['i64->ptr', probe], 64]], 6],
                                ['!=', [zext, i64, [load, i8, ['i64->ptr', probe], off]], cancel],
                                ['==', ['and', [zext, i64, [load, i16, ['i64->ptr', probe], 66]], 1], 0],
                                ['==', ['and', [zext, i64, [load, i16, ['i64->ptr', probe], ['+', off, 2]]], 1], 0],
                                ['and', ['==', mode, 0], ['<', [call, "rt_acr_sys_io_uring_enter", fd, 0, 0, 0, 0, 0], 0]]
                            ],
                            [progn, ['sys-void', close, fd], [ret, 0]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [ne, i64, [zext, i64, [load, i32, ['i64->ptr', p], 0]]],
                            [nc, i64, [zext, i64, [load, i32, ['i64->ptr', p], 4]]],
                            [arr, i64, [zext, i64, [load, i32, ['i64->ptr', p], 64]]],
                            [cqe, i64, [zext, i64, [load, i32, ['i64->ptr', p], 100]]],
                            [sl, i64, ['+', arr, ['*', ne, 4]]],
                            [cl, i64, ['+', cqe, ['*', nc, 16]]],
                            [one, i64, ['and', feat, 1]],
                            [slen, i64, ['if', ['and', ['!=', one, 0], ['>', cl, sl]], cl, sl]],
                            [elen, i64, ['*', ne, 64]],
                            [r, i64, 0]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['<=', ne, 0],
                                ['>', ne, 256],
                                ['!=', ['and', ne, ['-', ne, 1]], 0],
                                ['<', nc, ne],
                                ['!=', ['and', nc, ['-', nc, 1]], 0]
                            ],
                            [progn, ['sys-void', close, fd], [ret, 0]]
                        ],
                        ['set!', r, [sys, mmap, 0, 4096, 3, 34, -1, 0]],
                        ['if', ['<=', r, 0], [progn, ['sys-void', close, fd], [ret, 0]]],
                        [store, i64, ['i64->ptr', r], 0, fd],
                        [store, i64, ['i64->ptr', r], 32, slen],
                        [store, i64, ['i64->ptr', r], 40, cl],
                        [store, i64, ['i64->ptr', r], 48, elen],
                        [store, i64, ['i64->ptr', r], 224, ['+', r, 384]],
                        [store, i64, ['i64->ptr', r], 232, ['if', ['==', mode, 0], 1, 0]],
                        [store, i64, ['i64->ptr', r], 240, mode],
                        [
                            'let',
                            [[sq, i64, [sys, mmap, 0, slen, 3, 1, fd, 0]]],
                            ['if', ['<=', sq, 0], [progn, ['call-void', "rt_acr_uring_dispose", r], [ret, 0]]],
                            [store, i64, ['i64->ptr', r], 8, sq],
                            [
                                'let',
                                [[cq, i64, ['if', ['!=', one, 0], sq, [sys, mmap, 0, cl, 3, 1, fd, 134217728]]]],
                                ['if', ['<=', cq, 0], [progn, ['call-void', "rt_acr_uring_dispose", r], [ret, 0]]],
                                [store, i64, ['i64->ptr', r], 16, cq],
                                [
                                    'let',
                                    [[es, i64, [sys, mmap, 0, elen, 3, 1, fd, 268435456]]],
                                    ['if', ['<=', es, 0], [progn, ['call-void', "rt_acr_uring_dispose", r], [ret, 0]]],
                                    [store, i64, ['i64->ptr', r], 24, es]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [cq, i64, [load, i64, ['i64->ptr', r], 16]],
                                    [
                                        sm,
                                        i64,
                                        [zext, i64, [load, i32, ['i64->ptr', ['+', sq, [zext, i64, [load, i32, ['i64->ptr', p], 48]]]], 0]]
                                    ],
                                    [
                                        cm,
                                        i64,
                                        [zext, i64, [load, i32, ['i64->ptr', ['+', cq, [zext, i64, [load, i32, ['i64->ptr', p], 88]]]], 0]]
                                    ]
                                ],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['!=', sm, ['-', ne, 1]],
                                        ['!=', cm, ['-', nc, 1]],
                                        [
                                            '!=',
                                            [zext, i64, [load, i32, ['i64->ptr', ['+', sq, [zext, i64, [load, i32, ['i64->ptr', p], 52]]]], 0]],
                                            ne
                                        ],
                                        [
                                            '!=',
                                            [zext, i64, [load, i32, ['i64->ptr', ['+', cq, [zext, i64, [load, i32, ['i64->ptr', p], 92]]]], 0]],
                                            nc
                                        ]
                                    ],
                                    [progn, ['call-void', "rt_acr_uring_dispose", r], [ret, 0]]
                                ],
                                [store, i64, ['i64->ptr', r], 56, ['+', sq, [zext, i64, [load, i32, ['i64->ptr', p], 40]]]],
                                [store, i64, ['i64->ptr', r], 64, ['+', sq, [zext, i64, [load, i32, ['i64->ptr', p], 44]]]],
                                [store, i64, ['i64->ptr', r], 168, ['+', sq, [zext, i64, [load, i32, ['i64->ptr', p], 56]]]],
                                [store, i64, ['i64->ptr', r], 72, ['+', sq, arr]],
                                [store, i64, ['i64->ptr', r], 80, sm],
                                [store, i64, ['i64->ptr', r], 88, ne],
                                [store, i64, ['i64->ptr', r], 96, ['+', cq, [zext, i64, [load, i32, ['i64->ptr', p], 80]]]],
                                [store, i64, ['i64->ptr', r], 104, ['+', cq, [zext, i64, [load, i32, ['i64->ptr', p], 84]]]],
                                [store, i64, ['i64->ptr', r], 112, ['+', cq, cqe]],
                                [store, i64, ['i64->ptr', r], 120, cm],
                                [store, i64, ['i64->ptr', r], 136, ['+', cq, [zext, i64, [load, i32, ['i64->ptr', p], 96]]]]
                            ],
                            [store, i64, ['i64->ptr', r], 128, test_gen],
                            [store, i64, ['i64->ptr', r], 160, test_fail],
                            [ret, r]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_init_shards",
            [[shards, i64], [ns, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[i, i64, 0]],
                [
                    while,
                    ['<', i, ns],
                    [
                        'let',
                        [[ring, i64, [call, "rt_acr_uring_open", 0, 0]]],
                        [
                            'if',
                            ['==', ring, 0],
                            [
                                progn,
                                [
                                    while,
                                    ['>', i, 0],
                                    ['set!', i, ['-', i, 1]],
                                    [
                                        'let',
                                        [[sb, i64, ['+', shards, [shl, i, 7]]]],
                                        ['call-void', "rt_acr_uring_dispose", [load, i64, ['i64->ptr', sb], 40]],
                                        [store, i64, ['i64->ptr', sb], 40, 0]
                                    ]
                                ],
                                [ret]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', shards, [shl, i, 7]]], 40, ring]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_queue_locked",
            [[sb, i64], [w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[last, i64, [load, i64, ['i64->ptr', sb], 56]]],
                [store, i64, ['i64->ptr', w], 96, 0],
                [store, i64, ['i64->ptr', sb], 56, w],
                [
                    'if',
                    ['==', last, 0],
                    [progn, [store, i64, ['i64->ptr', sb], 48, w], ['call-void', "rt_acr_uring_kick", sb]],
                    [store, i64, ['i64->ptr', last], 96, w]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_enable_locked",
            [[r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', [load, i64, ['i64->ptr', r], 232], 0], [ret, 1]],
            [
                'let',
                [[rc, i64, [call, "rt_acr_sys_io_uring_register", [load, i64, ['i64->ptr', r], 0], 12, 0, 0]]],
                ['if', ['<', rc, 0], [progn, ['store-rel', i64, ['i64->ptr', r], 216, 1], [ret, 0]]]
            ],
            [store, i64, ['i64->ptr', r], 232, 1],
            [ret, 1]
        ],
        [
            routine,
            "rt_acr_uring_probe_mode",
            [[mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [apple, [ret, 0]],
                [
                    portable,
                    [
                        'let',
                        [[r, i64, [call, "rt_acr_uring_open", 1, mode]], [ok, i64, 0]],
                        ['if', ['==', r, 0], [ret, 0]],
                        [
                            'let',
                            [
                                [
                                    ev,
                                    i64,
                                    [
                                        'if',
                                        ['!=', [call, "rt_acr_uring_enable_locked", r], 0],
                                        [call, "rt_acr_sys_eventfd2", 1, 526336],
                                        -1
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['>=', ev, 0],
                                [
                                    'let',
                                    [[ts, ptr, [alloca, 16]], [arg, ptr, [alloca, 24]]],
                                    ['call-void', "rt_acr_uring_sqe", r, 0, 6, ev, 4294967297, 1],
                                    ['store-rel', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 64]], 0, [trunc, i32, 1]],
                                    [store, i64, ts, 0, 0],
                                    [store, i64, ts, 8, 100000000],
                                    [store, i64, arg, 0, 0],
                                    [store, i64, arg, 8, 0],
                                    [store, i64, arg, 16, ['ptr->i64', ts]],
                                    [
                                        'if',
                                        [
                                            'and',
                                            [
                                                '>=',
                                                [call, "rt_acr_sys_io_uring_enter", [load, i64, ['i64->ptr', r], 0], 1, 1, 9, ['ptr->i64', arg], 24],
                                                0
                                            ],
                                            ['!=', ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 104]], 0], [trunc, i32, 0]]
                                        ],
                                        [
                                            'let',
                                            [[c, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 112]]]],
                                            [
                                                'if',
                                                ['and', ['==', [load, i64, c, 0], 1], ['!=', ['and', [zext, i64, [load, i32, c, 12]], 2], 0]],
                                                ['set!', ok, 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_acr_uring_dispose", r],
                            ['if', ['>=', ev, 0], ['sys-void', close, ev]]
                        ],
                        [ret, ok]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_choose_mode",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                [
                    'and',
                    [
                        '!=',
                        [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring_defer"]], 25, 1, 0, 1],
                        0
                    ],
                    ['!=', [call, "rt_acr_uring_probe_mode", 12800], 0]
                ],
                [ret, 12801]
            ],
            ['if', ['!=', [call, "rt_acr_uring_probe_mode", 768], 0], [ret, 769]],
            [ret, [call, "rt_acr_uring_probe_mode", 0]]
        ],
        [
            routine,
            "rt_acr_uring_probe_multi",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [ret, ['if', ['!=', [call, "rt_acr_uring_choose_mode"], 0], 1, 0]]
        ],
        [
            routine,
            "rt_acr_uring_put_locked",
            [[r, i64], [op, i64], [fd, i64], [arg, i64], [id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0], [ret, 0]],
            [
                'if',
                [
                    'and',
                    ['>=', [call, "rt_acr_uring_pending", r], [load, i64, ['i64->ptr', r], 88]],
                    ['==', [call, "rt_acr_uring_flush_locked", r], 0]
                ],
                [ret, 0]
            ],
            [
                'let*',
                [
                    [st, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 64]]],
                    [tail, i64, [zext, i64, [load, i32, st, 0]]]
                ],
                ['call-void', "rt_acr_uring_sqe", r, tail, op, fd, arg, id],
                ['store-rel', i32, st, 0, [trunc, i32, ['+', tail, 1]]],
                [ret, ['+', tail, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_uring_pending",
            [[r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                ret,
                [
                    'and',
                    [
                        '-',
                        [zext, i64, ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 64]], 0]],
                        [zext, i64, ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 56]], 0]]
                    ],
                    4294967295
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_enter",
            [[r, i64], [n, i64], [minc, i64], [flags, i64], [arg, i64], [len, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [
                        rc,
                        i64,
                        [call, "rt_acr_sys_io_uring_enter", [load, i64, ['i64->ptr', r], 0], n, minc, flags, arg, len]
                    ]
                ],
                ['if', ['==', rc, -17], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_uring_eexist"]], 0, 1]],
                [ret, rc]
            ]
        ],
        [
            routine,
            "rt_acr_uring_flush_locked",
            [[r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[n, i64, [call, "rt_acr_uring_pending", r]]],
                [
                    while,
                    ['!=', n, 0],
                    [
                        'let',
                        [[rc, i64, [call, "rt_acr_uring_enter", r, n, 0, 1, 0, 0]]],
                        [
                            'if',
                            ['and', ['<', rc, 0], ['!=', rc, -4]],
                            [progn, ['store-rel', i64, ['i64->ptr', r], 216, 1], [ret, 0]]
                        ]
                    ],
                    ['set!', n, [call, "rt_acr_uring_pending", r]]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_uring_clear_queue",
            [[r, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[first, ptr, ['i64->ptr', ['+', r, 384]]], [b, i64, [load, i64, first, 0]]],
                [
                    while,
                    ['!=', b, 0],
                    [
                        'let',
                        [[next, i64, [load, i64, ['i64->ptr', b], 0]]],
                        ['sys-void', munmap, b, 4096],
                        ['set!', b, next]
                    ]
                ],
                [store, i64, first, 0, 0],
                ['store-rel', i64, first, 8, 0],
                [store, i64, ['i64->ptr', r], 224, ['+', r, 384]]
            ]
        ],
        [
            routine,
            "rt_acr_uring_enqueue_locked",
            [[r, i64], [id, i64], [out, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0], [ret, 0]],
            [
                'let*',
                [[b, i64, [load, i64, ['i64->ptr', r], 224]], [n, i64, [load, i64, ['i64->ptr', b], 8]]],
                [
                    'if',
                    ['==', n, ['if', ['==', b, ['+', r, 384]], 231, 255]],
                    [
                        'let',
                        [[next, i64, [sys, mmap, 0, 4096, 3, 34, -1, 0]]],
                        ['if', ['<=', next, 0], [progn, ['store-rel', i64, ['i64->ptr', r], 216, 1], [ret, 0]]],
                        [store, i64, ['i64->ptr', b], 0, next],
                        [store, i64, ['i64->ptr', r], 224, next],
                        ['set!', b, next],
                        ['set!', n, 0]
                    ]
                ],
                [
                    'let',
                    [[entry, ptr, ['i64->ptr', ['+', ['+', b, 16], [shl, n, 4]]]]],
                    [store, i64, entry, 0, id],
                    [store, i64, entry, 8, out]
                ],
                ['store-rel', i64, ['i64->ptr', b], 8, ['+', n, 1]],
                [
                    'if',
                    ['<', id, 0],
                    [store, i64, ['i64->ptr', r], 256, ['+', [load, i64, ['i64->ptr', r], 256], 1]]
                ],
                [
                    'if',
                    ['<', id, 0],
                    ['store-rel', i64, ['i64->ptr', r], 288, ['+', [load, i64, ['i64->ptr', r], 288], 1]]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_uring_submit_locked",
            [[sb, i64], [r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [b, i64, ['+', r, 384]],
                    [owner, i64, [load, i64, ['i64->ptr', sb], 64]],
                    [tk, i64, [load, i64, ['i64->ptr', r], 288]],
                    [tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]]
                ],
                [
                    while,
                    ['!=', b, 0],
                    [
                        'let',
                        [[i, i64, 0], [n, i64, [load, i64, ['i64->ptr', b], 8]]],
                        [
                            while,
                            ['<', i, n],
                            [
                                'let*',
                                [[entry, ptr, ['i64->ptr', ['+', ['+', b, 16], [shl, i, 4]]]], [id, i64, [load, i64, entry, 0]]],
                                [
                                    'if',
                                    ['<', id, 0],
                                    ['if', ['==', [call, "rt_acr_uring_put_locked", r, 14, -1, ['xor', id, -1], id], 0], [ret, 0]],
                                    [
                                        'let*',
                                        [[fd, i64, ['-', ['and', id, 131071], 1]], [sp, i64, ['+', tbl, [shl, fd, 6]]]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', ['and', ['load-acq', i64, ['i64->ptr', sp], 16], 255], owner],
                                                ['==', [load, i64, ['i64->ptr', sp], 24], id]
                                            ],
                                            [
                                                'let',
                                                [[arg, i64, ['or', [shl, ['or', 8219, [load, i64, entry, 8]], 32], 1]]],
                                                ['if', ['==', [call, "rt_acr_uring_put_locked", r, 6, fd, arg, id], 0], [ret, 0]],
                                                [store, i64, ['i64->ptr', sp], 48, 1],
                                                [store, i64, ['i64->ptr', r], 264, ['+', [load, i64, ['i64->ptr', r], 264], 1]]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ],
                    ['set!', b, [load, i64, ['i64->ptr', b], 0]]
                ],
                ['call-void', "rt_acr_uring_clear_queue", r],
                ['if', ['==', [call, "rt_acr_uring_flush_locked", r], 0], [ret, 0]],
                [tailcall, "rt_acr_uring_drain_locked", r, tk]
            ]
        ],
        [
            routine,
            "rt_acr_uring_local_p",
            [[sb, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cw, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]]],
                [
                    ret,
                    [
                        'if',
                        [
                            'and',
                            ['!=', cw, 0],
                            ['==', ['+', [load, i64, ['i64->ptr', cw], 72], 1], [load, i64, ['i64->ptr', sb], 64]]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_kick",
            [[sb, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[one, ptr, [alloca, 8]], [fd, i64, [load, i64, ['i64->ptr', sb], 16]]],
                [store, i64, one, 0, 1],
                [
                    'let',
                    [[rc, i64, [sys, write, fd, ['ptr->i64', one], 8]]],
                    [while, ['==', rc, -4], ['set!', rc, [sys, write, fd, ['ptr->i64', one], 8]]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_evfd_drain",
            [[sb, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [buf, i64, ['ptr->i64', [alloca, 8]]],
                    [fd, i64, [load, i64, ['i64->ptr', sb], 16]],
                    [rc, i64, [sys, read, fd, buf, 8]]
                ],
                [while, ['==', rc, -4], ['set!', rc, [sys, read, fd, buf, 8]]]
            ]
        ],
        [
            routine,
            "rt_acr_uring_unwatch_locked",
            [[r, i64], [sp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[p, i64, [load, i64, ['i64->ptr', sp], 32]], [n, i64, [load, i64, ['i64->ptr', sp], 40]]],
                ['if', ['!=', p, 0], [store, i64, ['i64->ptr', p], 40, n], [store, i64, ['i64->ptr', r], 184, n]],
                ['if', ['!=', n, 0], [store, i64, ['i64->ptr', n], 32, p]],
                [store, i64, ['i64->ptr', sp], 24, 0],
                [store, i64, ['i64->ptr', sp], 48, 0],
                [store, i64, ['i64->ptr', sp], 56, 0]
            ]
        ],
        [
            routine,
            "rt_acr_uring_cancel_token_locked",
            [[r, i64], [id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_acr_uring_enqueue_locked", r, ['xor', id, -1], 0]
        ],
        [
            routine,
            "rt_acr_uring_forget_locked",
            [[sb, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [owner, i64, [load, i64, ['i64->ptr', sb], 64]],
                    [r, i64, ['if', ['==', owner, 0], 0, [load, i64, ['i64->ptr', sb], 48]]],
                    [sp, i64, [call, "rt_acr_reactor_fdst_ptr", fd]]
                ],
                ['if', ['or', ['==', r, 0], ['==', sp, 0]], [ret, 0]],
                [
                    'let',
                    [[id, i64, [load, i64, ['i64->ptr', sp], 24]], [armed, i64, [load, i64, ['i64->ptr', sp], 48]]],
                    ['if', ['==', id, 0], [ret, ['load-acq', i64, ['i64->ptr', r], 216]]],
                    ['call-void', "rt_acr_uring_unwatch_locked", r, sp],
                    [store, i64, ['i64->ptr', r], 208, ['+', [load, i64, ['i64->ptr', r], 208], 1]],
                    [
                        'if',
                        ['!=', armed, 0],
                        [
                            progn,
                            ['if', ['==', [call, "rt_acr_uring_cancel_token_locked", r, id], 0], [ret, 1]],
                            [
                                'if',
                                ['!=', [call, "rt_acr_uring_local_p", sb], 0],
                                ['if', ['==', [call, "rt_acr_uring_submit_locked", sb, r], 0], [ret, 1]],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', r], 248, ['+', [load, i64, ['i64->ptr', r], 248], 1]],
                                    ['call-void', "rt_acr_uring_kick", sb]
                                ]
                            ]
                        ]
                    ],
                    [ret, ['load-acq', i64, ['i64->ptr', r], 216]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_watch_locked",
            [[r, i64], [sp, i64], [fd, i64], [out, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[old_id, i64, [load, i64, ['i64->ptr', sp], 24]]],
                [
                    'if',
                    ['!=', old_id, 0],
                    [
                        progn,
                        ['if', ['==', out, [load, i64, ['i64->ptr', sp], 56]], [ret, 1]],
                        [
                            'if',
                            [
                                'and',
                                ['!=', [load, i64, ['i64->ptr', sp], 48], 0],
                                ['==', [call, "rt_acr_uring_cancel_token_locked", r, old_id], 0]
                            ],
                            [ret, 0]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [gen, i64, ['+', [load, i64, ['i64->ptr', r], 128], 1]],
                    [id, i64, ['or', [shl, gen, 17], ['+', fd, 1]]]
                ],
                ['if', ['>=', gen, 70368744177664], [progn, ['store-rel', i64, ['i64->ptr', r], 216, 1], [ret, 0]]],
                ['if', ['==', [call, "rt_acr_uring_enqueue_locked", r, id, out], 0], [ret, 0]],
                [
                    'let',
                    [[st, i64, [zext, i64, [load, i32, ['i64->ptr', sp], 0]]]],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', sp], 24], 0],
                        [
                            'let',
                            [[old, i64, [load, i64, ['i64->ptr', r], 184]]],
                            [store, i64, ['i64->ptr', sp], 32, 0],
                            [store, i64, ['i64->ptr', sp], 40, old],
                            ['if', ['!=', old, 0], [store, i64, ['i64->ptr', old], 32, sp]],
                            [store, i64, ['i64->ptr', r], 184, sp]
                        ]
                    ],
                    [
                        'if',
                        ['==', ['and', st, 64], 0],
                        [
                            progn,
                            [
                                'store-rel',
                                i32,
                                ['i64->ptr', sp],
                                4,
                                [trunc, i32, ['and', ['+', [zext, i64, [load, i32, ['i64->ptr', sp], 4]], 1], 2147483647]]
                            ],
                            [store, i32, ['i64->ptr', sp], 0, [trunc, i32, ['or', st, 64]]]
                        ]
                    ],
                    [store, i64, ['i64->ptr', sp], 24, id],
                    [store, i64, ['i64->ptr', sp], 48, 0],
                    [store, i64, ['i64->ptr', sp], 56, out]
                ],
                [store, i64, ['i64->ptr', r], 128, gen],
                [store, i64, ['i64->ptr', r], 192, ['+', [load, i64, ['i64->ptr', r], 192], 1]],
                [
                    'let',
                    [[inject, i64, [load, i64, ['i64->ptr', r], 160]]],
                    [
                        'if',
                        ['>', inject, 0],
                        [store, i64, ['i64->ptr', r], 160, ['if', ['==', inject, 1], -1, ['-', inject, 1]]]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_uring_refresh_locked",
            [[r, i64], [sp, i64], [fd, i64], [more, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[w, i64, [load, i64, ['i64->ptr', sp], 8]], [active, i64, 0], [out, i64, 0]],
                [
                    while,
                    ['!=', w, 0],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', w], 112], 2],
                        [
                            progn,
                            ['set!', active, 1],
                            ['set!', out, ['and', [load, i64, ['i64->ptr', w], 24], 4]],
                            ['if', ['!=', out, 0], [break]]
                        ]
                    ],
                    ['set!', w, [load, i64, ['i64->ptr', w], 120]]
                ],
                ['if', ['==', more, 0], ['call-void', "rt_acr_uring_unwatch_locked", r, sp]],
                [
                    'if',
                    ['or', ['!=', more, 0], ['!=', active, 0]],
                    [call, "rt_acr_uring_watch_locked", r, sp, fd, out]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_writer_left_locked",
            [[sb, i64], [w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                [
                    'and',
                    ['==', [load, i64, ['i64->ptr', w], 112], 2],
                    ['!=', ['and', [load, i64, ['i64->ptr', w], 24], 4], 0]
                ],
                [
                    'let*',
                    [
                        [r, i64, [load, i64, ['i64->ptr', sb], 48]],
                        [fd, i64, [load, i64, ['i64->ptr', w], 16]],
                        [sp, i64, [call, "rt_acr_reactor_fdst_ptr", fd]]
                    ],
                    [
                        'if',
                        ['and', ['!=', r, 0], ['!=', [load, i64, ['i64->ptr', sp], 56], 0]],
                        [
                            progn,
                            ['call-void', "rt_acr_uring_refresh_locked", r, sp, fd, 2],
                            ['if', ['==', [call, "rt_acr_uring_local_p", sb], 0], ['call-void', "rt_acr_uring_kick", sb]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_migrate_locked",
            [[sb, i64], [r, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wake, i64, wake0], [whd, i64, ['+', sb, 24]], [sp, i64, [load, i64, ['i64->ptr', r], 184]]],
                [
                    while,
                    ['!=', sp, 0],
                    [store, i64, ['i64->ptr', sp], 24, 0],
                    [
                        store,
                        i32,
                        ['i64->ptr', sp],
                        0,
                        [trunc, i32, ['and', [zext, i64, [load, i32, ['i64->ptr', sp], 0]], -224]]
                    ],
                    ['set!', sp, [load, i64, ['i64->ptr', sp], 40]]
                ],
                ['call-void', "rt_acr_uring_dispose", r],
                ['store-rel', i64, ['i64->ptr', sb], 48, 0],
                [
                    'let',
                    [[w, i64, [load, i64, ['i64->ptr', whd], 0]]],
                    [
                        while,
                        ['!=', w, 0],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', w], 0]]],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', w], 112], 2],
                                [
                                    progn,
                                    ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                                    [store, i64, ['i64->ptr', w], 112, 0],
                                    [
                                        'let',
                                        [[rc, i64, [call, "rt_acr_reactor_epoll_link_locked", sb, w, 1]]],
                                        [
                                            'if',
                                            ['!=', rc, 0],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', w], 48, rc],
                                                [store, i64, ['i64->ptr', w], 0, wake],
                                                ['set!', wake, w]
                                            ],
                                            ['if', ['!=', [load, i64, ['i64->ptr', w], 32], 0], [call, "rt_acr_reactor_heap_push", sb, w]]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', w, n]
                        ]
                    ]
                ],
                [
                    'store-rel',
                    i64,
                    ['i64->ptr', sb],
                    40,
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', sb], 104], 0],
                        0,
                        [load, i64, ['i64->ptr', [load, i64, ['i64->ptr', sb], 96]], 0]
                    ]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_uring_harvest_locked",
            [[sb, i64], [r, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [ch, i64, [load, i64, ['i64->ptr', r], 96]],
                    [h, i64, [zext, i64, [load, i32, ['i64->ptr', ch], 0]]],
                    ['end', i64, [zext, i64, ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 104]], 0]]],
                    [cq, i64, [load, i64, ['i64->ptr', r], 112]],
                    [cm, i64, [load, i64, ['i64->ptr', r], 120]],
                    [whd, i64, ['+', sb, 24]],
                    [owner, i64, [load, i64, ['i64->ptr', sb], 64]],
                    [tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]],
                    [more_count, i64, 0],
                    [wake, i64, wake0]
                ],
                [
                    while,
                    ['!=', h, 'end'],
                    [
                        'let*',
                        [
                            [p, ptr, ['i64->ptr', ['+', cq, [shl, ['and', h, cm], 4]]]],
                            [id, i64, [load, i64, p, 0]],
                            [rev, i64, [sext, i64, [load, i32, p, 8]]],
                            [more, i64, ['and', [zext, i64, [load, i32, p, 12]], 2]]
                        ],
                        ['set!', h, ['and', ['+', h, 1], 4294967295]],
                        [
                            'if',
                            ['==', id, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', r], 176, 2],
                                ['if', ['<', rev, 0], ['store-rel', i64, ['i64->ptr', r], 216, 1]],
                                [continue]
                            ]
                        ],
                        [
                            'if',
                            ['<', id, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', r], 256, ['-', [load, i64, ['i64->ptr', r], 256], 1]],
                                [
                                    'if',
                                    ['==', rev, -114],
                                    [call, "rt_acr_uring_cancel_token_locked", r, ['xor', id, -1]],
                                    ['if', ['and', ['<', rev, 0], ['!=', rev, -2]], ['store-rel', i64, ['i64->ptr', r], 216, 1]]
                                ],
                                [continue]
                            ]
                        ],
                        [
                            'if',
                            ['==', more, 0],
                            [store, i64, ['i64->ptr', r], 264, ['-', [load, i64, ['i64->ptr', r], 264], 1]]
                        ],
                        [
                            'let*',
                            [
                                [fd, i64, ['-', ['and', id, 131071], 1]],
                                [sp, i64, ['if', ['u<', fd, 65536], ['+', tbl, [shl, fd, 6]], 0]]
                            ],
                            [
                                'if',
                                [
                                    'or',
                                    ['==', sp, 0],
                                    ['!=', ['and', ['load-acq', i64, ['i64->ptr', sp], 16], 255], owner],
                                    ['!=', [load, i64, ['i64->ptr', sp], 24], id]
                                ],
                                [continue]
                            ],
                            ['if', ['<', rev, 0], [progn, ['store-rel', i64, ['i64->ptr', r], 216, 1], [break]]],
                            ['if', ['!=', more, 0], ['set!', more_count, ['+', more_count, 1]]],
                            [
                                'let',
                                [[w, i64, [load, i64, ['i64->ptr', sp], 8]], [taken, i64, 0]],
                                [
                                    while,
                                    ['!=', w, 0],
                                    [
                                        'let',
                                        [[n, i64, [load, i64, ['i64->ptr', w], 120]], [em, i64, [load, i64, ['i64->ptr', w], 24]]],
                                        [
                                            'if',
                                            ['==', [load, i64, ['i64->ptr', w], 112], 2],
                                            [
                                                'if',
                                                [
                                                    'or',
                                                    ['!=', ['and', em, rev], 0],
                                                    ['!=', ['and', rev, 24], 0],
                                                    ['and', ['!=', ['and', em, 1], 0], ['!=', ['and', rev, 8192], 0]]
                                                ],
                                                [
                                                    progn,
                                                    ['set!', taken, ['or', taken, em]],
                                                    ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                                                    [store, i64, ['i64->ptr', w], 48, rev],
                                                    [store, i64, ['i64->ptr', w], 0, wake],
                                                    ['set!', wake, w]
                                                ]
                                            ]
                                        ],
                                        ['set!', w, n]
                                    ]
                                ],
                                ['call-void', "rt_acr_reactor_cache_edge_locked", sp, ['and', rev, -5], taken],
                                [
                                    'if',
                                    ['or', ['==', more, 0], ['!=', [load, i64, ['i64->ptr', sp], 56], 0]],
                                    ['call-void', "rt_acr_uring_refresh_locked", r, sp, fd, more]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['!=', more_count, 0],
                    [
                        progn,
                        [store, i64, ['i64->ptr', r], 200, ['+', [load, i64, ['i64->ptr', r], 200], more_count]],
                        [store, i64, ['i64->ptr', r], 272, 1]
                    ]
                ],
                ['store-rel', i32, ['i64->ptr', ch], 0, [trunc, i32, h]],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_uring_retire",
            [[sb, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[held, i64, 0], [wake, i64, 0]],
                ['call-void', "rt_acr_uring_kick", sb],
                [
                    while,
                    ['==', held, 0],
                    ['if', ['==', ['load-acq', i64, ['i64->ptr', sb], 48], 0], [ret]],
                    [
                        'let-mv',
                        [['_old', i64], [ok, b1]],
                        [cas, i64, ['i64->ptr', sb], 88, 0, 1],
                        ['if', ok, ['set!', held, 1], ['spin-hint']]
                    ]
                ],
                ['call-void', "rt_spin_lock", sb],
                [
                    'let',
                    [[r, i64, [load, i64, ['i64->ptr', sb], 48]]],
                    [
                        'if',
                        ['and', ['!=', r, 0], ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0]],
                        ['set!', wake, [call, "rt_acr_uring_migrate_locked", sb, r, 0]]
                    ]
                ],
                ['call-void', "rt_spin_unlock", sb],
                ['store-rel', i64, ['i64->ptr', sb], 88, 0],
                ['call-void', "rt_acr_reactor_wake_list", wake]
            ]
        ],
        [
            routine,
            "rt_acr_uring_bridge_locked",
            [[sb, i64], [r, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[bridge, i64, [load, i64, ['i64->ptr', r], 176]]],
                ['if', ['==', bridge, 1], [ret, wake0]],
                [
                    'let*',
                    [
                        [epfd, i64, [load, i64, ['i64->ptr', sb], 8]],
                        [buf, i64, ['ptr->i64', [alloca, 1024]]],
                        [wake, i64, wake0],
                        [n, i64, ['if', ['==', bridge, 0], 0, [call, "rt_acr_sys_epoll_pwait", epfd, buf, 64, 0, 0, 8]]]
                    ],
                    [
                        'if',
                        ['>', n, 0],
                        [
                            'let-mv',
                            [[ready, i64], [info, i64]],
                            [call, "rt_acr_reactor_dispatch_locked", sb, buf, n, wake],
                            ['set!', wake, ready],
                            ['if', ['!=', ['and', info, 1], 0], ['call-void', "rt_acr_reactor_evfd_drain", sb]]
                        ]
                    ],
                    [
                        'if',
                        ['!=', [call, "rt_acr_uring_put_locked", r, 6, epfd, [shl, 1, 32], 0], 0],
                        [store, i64, ['i64->ptr', r], 176, 1]
                    ],
                    [ret, wake]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_cq_ready",
            [[r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                ret,
                [
                    'if',
                    [
                        '!=',
                        [load, i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 96]], 0],
                        ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 104]], 0]
                    ],
                    1,
                    0
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_needs_enter",
            [[r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                ret,
                ['and', [zext, i64, ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 168]], 0]], 6]
            ]
        ],
        [
            routine,
            "rt_acr_uring_wait",
            [[r, i64], [ns, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[rc, i64, 0]],
                [
                    'if',
                    ['>', ns, 0],
                    [
                        'let',
                        [[ts, ptr, [alloca, 16]], [arg, ptr, [alloca, 24]]],
                        [store, i64, ts, 0, [sdiv, ns, 1000000000]],
                        [store, i64, ts, 8, [urem, ns, 1000000000]],
                        [store, i64, arg, 0, 0],
                        [store, i64, arg, 8, 0],
                        [store, i64, arg, 16, ['ptr->i64', ts]],
                        ['set!', rc, [call, "rt_acr_uring_enter", r, 0, 1, 9, ['ptr->i64', arg], 24]]
                    ],
                    ['set!', rc, [call, "rt_acr_uring_enter", r, 0, ['if', ['==', ns, 0], 0, 1], 1, 0, 0]]
                ],
                [
                    'if',
                    ['and', ['<', rc, 0], ['!=', rc, -4], ['!=', rc, -62], ['!=', rc, -11], ['!=', rc, -16]],
                    ['store-rel', i64, ['i64->ptr', r], 216, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_spin",
            [[r, i64], [ns, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['or', ['==', [load, i64, ['i64->ptr', r], 272], 0], ['and', ['>=', ns, 0], ['<', ns, 50000]]],
                [ret]
            ],
            [store, i64, ['i64->ptr', r], 272, 0],
            [
                'let',
                [[i, i64, 0]],
                [
                    while,
                    [
                        'and',
                        ['<', i, 32],
                        ['==', [call, "rt_acr_uring_cq_ready", r], 0],
                        ['==', [call, "rt_acr_uring_needs_enter", r], 0]
                    ],
                    ['spin-hint'],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_peer_locked",
            [[sb, i64], [r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wake, i64, 0], [raw, i64, ['if', ['==', [load, i64, ['i64->ptr', r], 176], 1], 0, 1]]],
                [
                    'let*',
                    [
                        [whd, i64, ['+', sb, 24]],
                        [cursor, i64, [load, i64, ['i64->ptr', r], 280]],
                        [w, i64, ['if', ['==', cursor, 0], [load, i64, ['i64->ptr', whd], 0], cursor]],
                        [pfds, i64, ['ptr->i64', [alloca, 512]]],
                        [waiters, i64, ['ptr->i64', [alloca, 512]]],
                        [ts, i64, ['ptr->i64', [alloca, 16]]],
                        [n, i64, 0],
                        [visited, i64, 0]
                    ],
                    [
                        while,
                        ['and', ['!=', w, 0], ['<', visited, 64]],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', w], 112], 2],
                            [
                                'let',
                                [[off, i64, [shl, n, 3]], [em, i64, ['and', [load, i64, ['i64->ptr', w], 24], 65535]]],
                                [store, i64, ['i64->ptr', waiters], off, w],
                                [
                                    store,
                                    i64,
                                    ['i64->ptr', pfds],
                                    off,
                                    [
                                        'or',
                                        [load, i64, ['i64->ptr', w], 16],
                                        [shl, ['or', em, ['if', ['!=', ['and', em, 1], 0], 8192, 0]], 32]
                                    ]
                                ],
                                ['set!', n, ['+', n, 1]]
                            ],
                            ['set!', raw, 1]
                        ],
                        ['set!', w, [load, i64, ['i64->ptr', w], 0]],
                        ['set!', visited, ['+', visited, 1]]
                    ],
                    [store, i64, ['i64->ptr', r], 280, w],
                    [store, i64, ['i64->ptr', ts], 0, 0],
                    [store, i64, ['i64->ptr', ts], 8, 0],
                    [
                        'if',
                        ['and', ['!=', n, 0], ['>', [sys, ppoll, pfds, n, ts, 0, 8], 0]],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<', i, n],
                                [
                                    'let',
                                    [[rev, i64, [zext, i64, [load, i16, ['i64->ptr', pfds], ['+', [shl, i, 3], 6]]]]],
                                    [
                                        'if',
                                        ['!=', rev, 0],
                                        [
                                            'let',
                                            [[ready, i64, [load, i64, ['i64->ptr', waiters], [shl, i, 3]]]],
                                            ['call-void', "rt_acr_reactor_unlink_locked", whd, ready],
                                            ['call-void', "rt_acr_uring_writer_left_locked", sb, ready],
                                            [store, i64, ['i64->ptr', ready], 48, ['if', ['!=', ['and', rev, 32], 0], -9, rev]],
                                            [store, i64, ['i64->ptr', ready], 0, wake],
                                            ['set!', wake, ready]
                                        ]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['!=', raw, 0],
                    [
                        'let*',
                        [
                            [buf, i64, ['ptr->i64', [alloca, 1024]]],
                            [n, i64, [call, "rt_acr_sys_epoll_pwait", [load, i64, ['i64->ptr', sb], 8], buf, 64, 0, 0, 8]]
                        ],
                        [
                            'if',
                            ['>', n, 0],
                            [
                                'let-mv',
                                [[ready, i64], ['_info', i64]],
                                [call, "rt_acr_reactor_dispatch_locked", sb, buf, n, wake],
                                ['set!', wake, ready]
                            ]
                        ]
                    ]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_uring_inline_poll",
            [[sb, i64], [r, i64], [ns, i64], [own, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wake, i64, 0], [may_wait, i64, ns], [pass, i64, 0]],
                [
                    'if',
                    [
                        'and',
                        ['!=', own, 0],
                        ['==', [load, i64, ['i64->ptr', r], 176], 1],
                        ['==', ['load-acq', i64, ['i64->ptr', r], 392], 0],
                        ['==', ['load-acq', i64, ['i64->ptr', r], 312], 0],
                        ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                        ['==', ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 136]], 0], [trunc, i32, 0]],
                        ['==', [call, "rt_acr_uring_cq_ready", r], 0]
                    ],
                    [
                        progn,
                        ['if', ['!=', ns, 0], ['call-void', "rt_acr_uring_spin", r, ns]],
                        [
                            'if',
                            ['==', [call, "rt_acr_uring_cq_ready", r], 0],
                            [
                                'if',
                                ['or', ['!=', ns, 0], ['!=', [call, "rt_acr_uring_needs_enter", r], 0]],
                                ['call-void', "rt_acr_uring_wait", r, ns],
                                [ret, 0]
                            ]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['==', [call, "rt_acr_uring_cq_ready", r], 0],
                                ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                                ['==', ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 136]], 0], [trunc, i32, 0]]
                            ],
                            [ret, 0]
                        ],
                        ['set!', may_wait, 0]
                    ]
                ],
                [
                    while,
                    ['<', pass, 2],
                    ['call-void', "rt_spin_lock", sb],
                    [
                        'if',
                        ['!=', [call, "rt_acr_uring_cq_ready", r], 0],
                        ['set!', wake, [call, "rt_acr_uring_harvest_locked", sb, r, wake]]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['!=', own, 0],
                            ['==', pass, 0],
                            ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                            ['>=', [load, i64, ['i64->ptr', r], 160], 0],
                            ['!=', [call, "rt_acr_uring_enable_locked", r], 0]
                        ],
                        [
                            'let*',
                            [[bridge, i64, [load, i64, ['i64->ptr', r], 176]], [queued, i64, [load, i64, ['i64->ptr', r], 392]]],
                            ['if', ['==', bridge, 2], ['set!', may_wait, 0]],
                            ['if', ['!=', bridge, 1], ['set!', wake, [call, "rt_acr_uring_bridge_locked", sb, r, wake]]],
                            [
                                'if',
                                ['or', ['!=', queued, 0], ['!=', bridge, 1], ['!=', [load, i64, ['i64->ptr', r], 312], 0]],
                                [call, "rt_acr_uring_submit_locked", sb, r]
                            ]
                        ]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                            ['<', [load, i64, ['i64->ptr', r], 160], 0],
                            ['!=', ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 136]], 0], [trunc, i32, 0]]
                        ],
                        [
                            progn,
                            ['set!', wake, [call, "rt_acr_uring_migrate_locked", sb, r, wake]],
                            ['call-void', "rt_spin_unlock", sb],
                            [ret, wake]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['==', own, 0], ['==', wake, 0], ['>', [load, i64, ['i64->ptr', sb], 32], 0]],
                        ['set!', wake, [call, "rt_acr_uring_peer_locked", sb, r]]
                    ],
                    ['call-void', "rt_spin_unlock", sb],
                    ['if', ['or', ['==', own, 0], ['!=', pass, 0], ['!=', wake, 0]], [ret, wake]],
                    [
                        'if',
                        ['==', [call, "rt_acr_uring_cq_ready", r], 0],
                        [
                            'if',
                            ['or', ['!=', may_wait, 0], ['!=', [call, "rt_acr_uring_needs_enter", r], 0]],
                            ['call-void', "rt_acr_uring_wait", r, may_wait],
                            [ret, wake]
                        ]
                    ],
                    ['set!', pass, 1]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_uring_cancel_locked",
            [[sb, i64], [w, i64], [res, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[id, i64, [load, i64, ['i64->ptr', w], 104]]],
                [store, i64, ['i64->ptr', w], 48, res],
                [store, i64, ['i64->ptr', w], 104, ['xor', id, -1]],
                [
                    'if',
                    ['>', id, 0],
                    [
                        'let',
                        [[r, i64, [load, i64, ['i64->ptr', sb], 40]]],
                        [store, i64, ['i64->ptr', w], 72, 7],
                        [store, i64, ['i64->ptr', w], 0, [load, i64, ['i64->ptr', r], 144]],
                        [store, i64, ['i64->ptr', r], 144, w],
                        ['call-void', "rt_acr_uring_queue_locked", sb, w]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_cancel_slot",
            [[r, i64], [id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[slot, i64, ['+', r, 144]]],
                [
                    while,
                    ['!=', [load, i64, ['i64->ptr', slot], 0], 0],
                    [
                        'let',
                        [[w, i64, [load, i64, ['i64->ptr', slot], 0]]],
                        ['if', ['==', [load, i64, ['i64->ptr', w], 104], id], [ret, slot]],
                        ['set!', slot, w]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_uring_cancel_done",
            [[slot, i64], [clear, i64], [wake, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [w, i64, [load, i64, ['i64->ptr', slot], 0]],
                    [state, i64, ['and', [load, i64, ['i64->ptr', w], 72], ['xor', clear, -1]]]
                ],
                [store, i64, ['i64->ptr', w], 72, state],
                ['if', ['!=', state, 0], [ret, wake]],
                [store, i64, ['i64->ptr', slot], 0, [load, i64, ['i64->ptr', w], 0]],
                [store, i64, ['i64->ptr', w], 0, wake],
                [ret, w]
            ]
        ],
        [
            routine,
            "rt_acr_uring_sqe",
            [[r, i64], [tail, i64], [op, i64], [fd, i64], [arg, i64], [id, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [slot, i64, ['and', tail, [load, i64, ['i64->ptr', r], 80]]],
                    [p, ptr, ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 24], [shl, slot, 6]]]],
                    [arr, ptr, ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 72], [shl, slot, 2]]]]
                ],
                [store, i64, p, 0, ['or', op, [shl, fd, 32]]],
                [store, i64, p, 8, 0],
                [store, i64, p, 16, ['if', ['or', ['==', op, 7], ['==', op, 14]], arg, 0]],
                [store, i64, p, 24, ['if', ['==', op, 6], arg, 0]],
                [store, i64, p, 32, id],
                [store, i64, p, 40, 0],
                [store, i64, p, 48, 0],
                [store, i64, p, 56, 0],
                [store, i32, arr, 0, [trunc, i32, slot]]
            ]
        ],
        [
            routine,
            "rt_acr_uring_find_locked",
            [[whd, i64], [id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[fd, i64, ['-', ['and', id, 4294967295], 1]]],
                ['if', ['!=', [call, "rt_acr_reactor_shard_ptr", fd], ['-', whd, 24]], [ret, 0]],
                [
                    'let-mv',
                    [[c0, i64], [noff, i64]],
                    [call, "rt_acr_reactor_fd_iter", whd, fd],
                    [
                        'let',
                        [[w, i64, c0]],
                        [
                            while,
                            ['!=', w, 0],
                            ['if', ['==', [load, i64, ['i64->ptr', w], 104], id], [ret, w]],
                            ['set!', w, [load, i64, ['i64->ptr', ['+', w, noff]], 0]]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_uring_token_locked",
            [[sb, i64], [r, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[gen, i64, [load, i64, ['i64->ptr', r], 128]]],
                [
                    while,
                    ['==', 1, 1],
                    ['set!', gen, ['+', gen, 1]],
                    ['if', ['>', gen, 2147483646], [progn, ['set!', gen, 1], [store, i64, ['i64->ptr', r], 152, 1]]],
                    [
                        'let',
                        [[token, i64, ['or', [shl, gen, 32], ['+', fd, 1]]]],
                        [
                            'if',
                            [
                                'or',
                                ['==', [load, i64, ['i64->ptr', r], 152], 0],
                                [
                                    'and',
                                    ['==', [call, "rt_acr_uring_find_locked", ['+', sb, 24], token], 0],
                                    ['==', [call, "rt_acr_uring_cancel_slot", r, ['xor', token, -1]], 0]
                                ]
                            ],
                            [progn, [store, i64, ['i64->ptr', r], 128, gen], [ret, token]]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_expire_locked",
            [[sb, i64], [now, i64], [wake0, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [hint, i64, ['if', ['==', [load, i64, ['i64->ptr', sb], 64], 0], 32, 40]],
                    [whd, i64, ['+', sb, 24]],
                    [hp, i64, [load, i64, ['i64->ptr', sb], 96]],
                    [wake, i64, wake0],
                    [cnt, i64, 0]
                ],
                [
                    while,
                    ['>', [load, i64, ['i64->ptr', sb], 104], 0],
                    ['if', ['or', ['>=', cnt, 256], ['>', [load, i64, ['i64->ptr', hp], 0], now]], [break]],
                    [
                        'let',
                        [[w, i64, [load, i64, ['i64->ptr', hp], 8]]],
                        [
                            'if',
                            ['and', ['!=', [load, i64, ['i64->ptr', w], 144], 0], ['<', now, 4611686018427387904]],
                            [
                                progn,
                                [store, i64, ['i64->ptr', w], 32, ['+', now, [load, i64, ['i64->ptr', w], 144]]],
                                [store, i64, ['i64->ptr', w], 144, 0],
                                ['call-void', "rt_acr_reactor_heap_remove", sb, w],
                                [call, "rt_acr_reactor_heap_push", sb, w],
                                ['set!', hp, [load, i64, ['i64->ptr', sb], 96]],
                                ['set!', cnt, ['+', cnt, 1]],
                                [continue]
                            ]
                        ],
                        ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', w], 112], 2],
                            ['call-void', "rt_acr_uring_writer_left_locked", sb, w]
                        ],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', w], 112], 1],
                            ['call-void', "rt_acr_uring_cancel_locked", sb, w, 0],
                            [
                                'let',
                                [[fd, i64, [load, i64, ['i64->ptr', w], 16]]],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', [load, i64, ['i64->ptr', w], 112], 0],
                                        ['==', [call, "rt_acr_reactor_fd_et_locked", fd], 0]
                                    ],
                                    ['call-void', "rt_acr_reactor_rearm_or_del_locked", whd, [load, i64, ['i64->ptr', sb], 8], fd]
                                ],
                                [store, i64, ['i64->ptr', w], 48, 0],
                                [store, i64, ['i64->ptr', w], 0, wake],
                                ['set!', wake, w]
                            ]
                        ]
                    ],
                    ['set!', cnt, ['+', cnt, 1]]
                ],
                [
                    'let',
                    [
                        [
                            next,
                            i64,
                            ['if', ['>', [load, i64, ['i64->ptr', sb], 104], 0], [load, i64, ['i64->ptr', hp], 0], 0]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['+', sb, hint]], 0, next],
                    [ret, next, wake]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_stage_locked",
            [[sb, i64], [r, i64], [tail0, i64], [arm, i64], [wake0, i64]],
            '->',
            [i64, i64, i64],
            [attrs, noguard],
            [
                'let',
                [[tail, i64, tail0], [wake, i64, wake0], [left, i64, [load, i64, ['i64->ptr', r], 88]]],
                [
                    'if',
                    ['!=', arm, 0],
                    [
                        progn,
                        ['call-void', "rt_acr_uring_sqe", r, tail, 6, [load, i64, ['i64->ptr', sb], 8], [shl, 1, 32], 0],
                        ['set!', tail, ['+', tail, 1]],
                        ['set!', left, ['-', left, 1]]
                    ]
                ],
                [
                    while,
                    ['>', left, 0],
                    [
                        'let',
                        [[w, i64, [load, i64, ['i64->ptr', sb], 48]]],
                        ['if', ['==', w, 0], [break]],
                        [
                            'let*',
                            [[n, i64, [load, i64, ['i64->ptr', w], 96]], [id, i64, [load, i64, ['i64->ptr', w], 104]]],
                            [store, i64, ['i64->ptr', sb], 48, n],
                            ['if', ['==', n, 0], [store, i64, ['i64->ptr', sb], 56, 0]],
                            [
                                'if',
                                ['<', id, 0],
                                [
                                    'if',
                                    ['==', id, -1],
                                    [progn, [store, i64, ['i64->ptr', w], 0, wake], ['set!', wake, w]],
                                    [
                                        'let',
                                        [[slot, i64, [call, "rt_acr_uring_cancel_slot", r, id]]],
                                        [
                                            'if',
                                            ['==', ['and', [load, i64, ['i64->ptr', w], 72], 1], 0],
                                            ['set!', wake, [call, "rt_acr_uring_cancel_done", slot, 6, wake]],
                                            [
                                                progn,
                                                ['call-void', "rt_acr_uring_sqe", r, tail, 7, -1, ['xor', id, -1], id],
                                                ['set!', tail, ['+', tail, 1]],
                                                ['set!', left, ['-', left, 1]],
                                                ['set!', wake, [call, "rt_acr_uring_cancel_done", slot, 4, wake]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [fd, i64, [load, i64, ['i64->ptr', w], 16]],
                                        [token, i64, [call, "rt_acr_uring_token_locked", sb, r, fd]],
                                        [inject, i64, [load, i64, ['i64->ptr', r], 160]]
                                    ],
                                    [store, i64, ['i64->ptr', w], 104, token],
                                    [
                                        'call-void',
                                        "rt_acr_uring_sqe",
                                        r,
                                        tail,
                                        6,
                                        fd,
                                        [shl, ['and', [load, i64, ['i64->ptr', w], 24], 65535], 32],
                                        token
                                    ],
                                    [
                                        'if',
                                        ['>', inject, 0],
                                        [store, i64, ['i64->ptr', r], 160, ['if', ['==', inject, 1], -1, ['-', inject, 1]]]
                                    ],
                                    ['set!', tail, ['+', tail, 1]],
                                    ['set!', left, ['-', left, 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['store-rel', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 64]], 0, [trunc, i32, tail]],
                [ret, ['-', tail, tail0], wake, ['if', ['==', [load, i64, ['i64->ptr', sb], 48], 0], 0, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_uring_fail",
            [[sb, i64], [r, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[whd, i64, ['+', sb, 24]], [wake, i64, 0]],
                ['call-void', "rt_spin_lock", sb],
                [
                    'let',
                    [[w, i64, [load, i64, ['i64->ptr', sb], 48]]],
                    [
                        while,
                        ['!=', w, 0],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', w], 96]]],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', w], 104], -1],
                                [progn, [store, i64, ['i64->ptr', w], 0, wake], ['set!', wake, w]]
                            ],
                            ['set!', w, n]
                        ]
                    ]
                ],
                [
                    'let',
                    [[w, i64, [load, i64, ['i64->ptr', r], 144]]],
                    [
                        while,
                        ['!=', w, 0],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', w], 0]]],
                            [store, i64, ['i64->ptr', w], 0, wake],
                            ['set!', wake, w],
                            ['set!', w, n]
                        ]
                    ]
                ],
                ['call-void', "rt_acr_uring_dispose", r],
                [store, i64, ['i64->ptr', sb], 48, 0],
                [store, i64, ['i64->ptr', sb], 56, 0],
                [
                    'let',
                    [[w, i64, [load, i64, ['i64->ptr', whd], 0]]],
                    [
                        while,
                        ['!=', w, 0],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', w], 0]]],
                            [
                                'if',
                                ['!=', [load, i64, ['i64->ptr', w], 112], 0],
                                [
                                    progn,
                                    ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                                    [store, i64, ['i64->ptr', w], 112, 0],
                                    [
                                        'let',
                                        [[rc, i64, [call, "rt_acr_reactor_epoll_link_locked", sb, w, 1]]],
                                        [
                                            'if',
                                            ['!=', rc, 0],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', w], 48, rc],
                                                [store, i64, ['i64->ptr', w], 0, wake],
                                                ['set!', wake, w]
                                            ],
                                            ['if', ['!=', [load, i64, ['i64->ptr', w], 32], 0], [call, "rt_acr_reactor_heap_push", sb, w]]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', w, n]
                        ]
                    ]
                ],
                [
                    'store-rel',
                    i64,
                    ['i64->ptr', sb],
                    32,
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', sb], 104], 0],
                        0,
                        [load, i64, ['i64->ptr', [load, i64, ['i64->ptr', sb], 96]], 0]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', sb], 40, 0],
                ['call-void', "rt_spin_unlock", sb],
                ['call-void', "rt_acr_reactor_wake_list", wake]
            ]
        ],
        [
            routine,
            "rt_acr_uring_entry",
            [[sb, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [r, i64, [load, i64, ['i64->ptr', sb], 40]],
                    [fd, i64, [load, i64, ['i64->ptr', r], 0]],
                    [epfd, i64, [load, i64, ['i64->ptr', sb], 8]],
                    [whd, i64, ['+', sb, 24]],
                    [sh, i64, [load, i64, ['i64->ptr', r], 56]],
                    [st, i64, [load, i64, ['i64->ptr', r], 64]],
                    [ch, i64, [load, i64, ['i64->ptr', r], 96]],
                    [ct, i64, [load, i64, ['i64->ptr', r], 104]],
                    [cq, i64, [load, i64, ['i64->ptr', r], 112]],
                    [cm, i64, [load, i64, ['i64->ptr', r], 120]],
                    [overflow, i64, [load, i64, ['i64->ptr', r], 136]],
                    [evbuf, i64, ['ptr->i64', [alloca, 1024]]],
                    [arg, i64, ['ptr->i64', [alloca, 24]]],
                    [ts, i64, ['ptr->i64', [alloca, 16]]],
                    [retry_ts, i64, ['ptr->i64', [alloca, 16]]],
                    [arm, i64, 1],
                    [retries, i64, 0],
                    [failed, i64, 0]
                ],
                [store, i64, ['i64->ptr', retry_ts], 0, 0],
                [store, i64, ['i64->ptr', retry_ts], 8, 1000000],
                [store, i64, ['i64->ptr', arg], 0, 0],
                [store, i64, ['i64->ptr', arg], 8, 0],
                [store, i64, ['i64->ptr', arg], 16, ts],
                [
                    while,
                    ['==', failed, 0],
                    [
                        'let',
                        [[wake, i64, 0], [submit, i64, 0], [more, i64, 0], [next, i64, 0]],
                        ['call-void', "rt_spin_lock", sb],
                        ['if', ['!=', ['load-acq', i32, ['i64->ptr', overflow], 0], [trunc, i32, 0]], ['set!', failed, 1]],
                        [
                            'let',
                            [
                                [h, i64, [zext, i64, [load, i32, ['i64->ptr', ch], 0]]],
                                [t0, i64, [zext, i64, ['load-acq', i32, ['i64->ptr', ct], 0]]]
                            ],
                            ['if', ['!=', h, t0], ['set!', retries, 0]],
                            [
                                while,
                                ['and', ['==', failed, 0], ['!=', h, t0]],
                                [
                                    'let*',
                                    [
                                        [p, ptr, ['i64->ptr', ['+', cq, [shl, ['and', h, cm], 4]]]],
                                        [id, i64, [load, i64, p, 0]],
                                        [res, i64, [sext, i64, [load, i32, p, 8]]]
                                    ],
                                    [
                                        'if',
                                        ['==', id, 0],
                                        [
                                            'if',
                                            ['<', res, 0],
                                            ['set!', failed, 1],
                                            [
                                                'let',
                                                [[n, i64, [call, "rt_acr_sys_epoll_pwait", epfd, evbuf, 64, 0, 0, 8]]],
                                                [
                                                    'if',
                                                    ['>', n, 0],
                                                    [
                                                        'let-mv',
                                                        [[ready, i64], [info, i64]],
                                                        [call, "rt_acr_reactor_dispatch_locked", sb, evbuf, n, wake],
                                                        ['set!', wake, ready],
                                                        ['if', ['!=', ['and', info, 1], 0], ['call-void', "rt_acr_reactor_evfd_drain", sb]]
                                                    ],
                                                    ['if', ['and', ['<', n, 0], ['!=', n, -4]], ['set!', failed, 1]]
                                                ],
                                                ['set!', arm, 1]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['<', id, 0],
                                            [
                                                'if',
                                                ['and', ['<', res, 0], ['!=', res, -2], ['!=', res, -114]],
                                                ['set!', failed, 1],
                                                [
                                                    'let',
                                                    [[slot, i64, [call, "rt_acr_uring_cancel_slot", r, id]]],
                                                    ['if', ['!=', slot, 0], ['set!', wake, [call, "rt_acr_uring_cancel_done", slot, 2, wake]]]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [[w, i64, [call, "rt_acr_uring_find_locked", whd, id]]],
                                                [
                                                    'if',
                                                    ['!=', w, 0],
                                                    [
                                                        'if',
                                                        ['<', res, 0],
                                                        ['set!', failed, 1],
                                                        [
                                                            progn,
                                                            ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                                                            [store, i64, ['i64->ptr', w], 48, res],
                                                            [store, i64, ['i64->ptr', w], 0, wake],
                                                            ['set!', wake, w]
                                                        ]
                                                    ],
                                                    [
                                                        'let',
                                                        [[slot, i64, [call, "rt_acr_uring_cancel_slot", r, ['xor', id, -1]]]],
                                                        ['if', ['!=', slot, 0], ['set!', wake, [call, "rt_acr_uring_cancel_done", slot, 1, wake]]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', h, ['and', ['+', h, 1], 4294967295]]
                            ],
                            ['store-rel', i32, ['i64->ptr', ch], 0, [trunc, i32, h]]
                        ],
                        [
                            'if',
                            ['==', failed, 0],
                            [
                                progn,
                                [
                                    'if',
                                    ['!=', [load, i64, ['i64->ptr', sb], 32], 0],
                                    [
                                        'let*',
                                        [
                                            [now, i64, [call, "rt_w1s_now_ns"]],
                                            [sample, i64, ['if', ['<', now, 0], 9223372036854775807, now]]
                                        ],
                                        [
                                            while,
                                            ['==', 1, 1],
                                            [
                                                'let-mv',
                                                [[deadline, i64], [ready, i64]],
                                                [call, "rt_acr_reactor_expire_locked", sb, sample, wake],
                                                ['set!', next, deadline],
                                                ['set!', wake, ready]
                                            ],
                                            ['if', ['or', ['==', next, 0], ['>', next, sample]], [break]],
                                            ['call-void', "rt_spin_unlock", sb],
                                            ['call-void', "rt_acr_reactor_wake_list", wake],
                                            ['set!', wake, 0],
                                            ['call-void', "rt_spin_lock", sb]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [
                                        [tail, i64, [zext, i64, [load, i32, ['i64->ptr', st], 0]]],
                                        [head, i64, [zext, i64, ['load-acq', i32, ['i64->ptr', sh], 0]]]
                                    ],
                                    [
                                        'if',
                                        ['==', head, tail],
                                        [
                                            'if',
                                            ['<', [load, i64, ['i64->ptr', r], 160], 0],
                                            ['set!', failed, 1],
                                            [
                                                'let-mv',
                                                [[count, i64], [ready, i64], [backlog, i64]],
                                                [call, "rt_acr_uring_stage_locked", sb, r, tail, arm, wake],
                                                ['set!', submit, count],
                                                ['set!', wake, ready],
                                                ['set!', more, ['if', ['<', [load, i64, ['i64->ptr', r], 160], 0], 1, backlog]],
                                                ['set!', arm, 0]
                                            ]
                                        ],
                                        [progn, ['set!', submit, ['and', ['-', tail, head], 4294967295]], ['set!', more, 1]]
                                    ]
                                ]
                            ]
                        ],
                        ['call-void', "rt_spin_unlock", sb],
                        ['call-void', "rt_acr_reactor_wake_list", wake],
                        [
                            'if',
                            ['==', failed, 0],
                            [
                                'let',
                                [[flags, i64, 1], [ap, i64, 0], [alen, i64, 0], [minc, i64, ['if', ['==', more, 0], 1, 0]]],
                                [
                                    'if',
                                    ['and', ['!=', minc, 0], ['!=', next, 0]],
                                    [
                                        'let',
                                        [[ns, i64, ['-', next, [call, "rt_w1s_now_ns"]]]],
                                        [
                                            'if',
                                            ['<=', ns, 0],
                                            ['set!', minc, 0],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ts], 0, [sdiv, ns, 1000000000]],
                                                [store, i64, ['i64->ptr', ts], 8, [urem, ns, 1000000000]],
                                                ['set!', flags, 9],
                                                ['set!', ap, arg],
                                                ['set!', alen, 24]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', minc, 0],
                                        ['==', submit, 0],
                                        [
                                            '==',
                                            ['and', [zext, i64, ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 168]], 0]], 6],
                                            0
                                        ]
                                    ],
                                    [continue]
                                ],
                                [
                                    'let',
                                    [[rc, i64, [call, "rt_acr_sys_io_uring_enter", fd, submit, minc, flags, ap, alen]]],
                                    [
                                        'if',
                                        ['or', ['==', rc, -11], ['==', rc, -16]],
                                        [
                                            progn,
                                            ['set!', retries, ['+', retries, 1]],
                                            ['if', ['>=', retries, 64], ['set!', failed, 1], ['sys-void', nanosleep, retry_ts, 0]]
                                        ],
                                        [
                                            progn,
                                            ['set!', retries, 0],
                                            ['if', ['and', ['<', rc, 0], ['!=', rc, -4], ['!=', rc, -62]], ['set!', failed, 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_acr_uring_fail", sb, r],
                [tailcall, "rt_acr_reactor_entry", sb]
            ]
        ]
    ].

%% Return the close-release routines: a ring owner's multishot poll pins its socket until that owner runs the cancel.
% local
xa_acr_reactor_close_routines() ->
    [
        [
            routine,
            "rt_acr_uring_drain_locked",
            [[r, i64], [tk, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [live, i64, [load, i64, ['i64->ptr', r], 264]],
                    [
                        left,
                        i64,
                        [
                            'if',
                            ['==', ['and', [load, i64, ['i64->ptr', r], 240], 8192], 0],
                            0,
                            ['+', [shr, ['if', ['<', live, 0], 0, live], 3], 4]
                        ]
                    ]
                ],
                ['if', ['and', ['>', left, 0], ['==', [load, i64, ['i64->ptr', r], 312], 0]], [ret, 1]],
                [
                    while,
                    ['and', ['>', left, 0], ['!=', ['and', [call, "rt_acr_uring_needs_enter", r], 4], 0]],
                    ['call-void', "rt_acr_uring_wait", r, 0],
                    ['set!', left, ['-', left, 1]]
                ],
                ['if', ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0], [ret, 0]],
                [store, i64, ['i64->ptr', r], 312, 0],
                ['store-rel', i64, ['i64->ptr', r], 296, tk],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_uring_close_sync",
            [[sp, i64], [moved, i64], [req, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]],
                    [
                        n,
                        i64,
                        [
                            'if',
                            ['==', moved, 0],
                            1,
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]
                        ]
                    ],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, n],
                    [
                        'let',
                        [
                            [sb, i64, ['if', ['==', moved, 0], sp, ['+', shs, [shl, i, 7]]]],
                            [r, i64, 0],
                            [tk, i64, 0],
                            [own, i64, 0],
                            [bad, i64, 0]
                        ],
                        ['call-void', "rt_spin_lock", sb],
                        [
                            'set!',
                            r,
                            ['if', ['==', [load, i64, ['i64->ptr', sb], 64], 0], 0, [load, i64, ['i64->ptr', sb], 48]]
                        ],
                        [
                            'set!',
                            bad,
                            ['if', ['and', ['!=', r, 0], ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0]], 1, 0]
                        ],
                        [
                            'if',
                            ['and', ['==', bad, 0], ['!=', r, 0], ['!=', [load, i64, ['i64->ptr', r], 232], 0]],
                            [
                                progn,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', req, 0],
                                        ['!=', [load, i64, ['i64->ptr', r], 296], [load, i64, ['i64->ptr', r], 288]]
                                    ],
                                    [
                                        progn,
                                        ['store-rel', i64, ['i64->ptr', r], 312, 1],
                                        ['set!', tk, [load, i64, ['i64->ptr', r], 288]]
                                    ]
                                ],
                                ['set!', own, [call, "rt_acr_uring_local_p", sb]],
                                ['if', ['and', ['==', own, 0], ['!=', tk, 0]], ['call-void', "rt_acr_uring_kick", sb]],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', own, 0],
                                        ['or', ['!=', [load, i64, ['i64->ptr', r], 392], 0], ['!=', [load, i64, ['i64->ptr', r], 312], 0]]
                                    ],
                                    ['set!', bad, ['if', ['==', [call, "rt_acr_uring_submit_locked", sb, r], 0], 1, 0]]
                                ]
                            ]
                        ],
                        ['call-void', "rt_spin_unlock", sb],
                        ['if', ['!=', bad, 0], ['call-void', "rt_acr_uring_retire", sb]],
                        ['if', ['and', ['!=', tk, 0], ['==', own, 0]], ['call-void', "rt_acr_uring_await_ack", sb, r, tk]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_await_ack",
            [[sb, i64], [r, i64], [tk, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [ts, i64, ['ptr->i64', [alloca, 16]]],
                    [warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]],
                    [
                        w,
                        i64,
                        ['if', ['==', warr, 0], 0, ['+', warr, ['*', ['-', [load, i64, ['i64->ptr', sb], 64], 1], 192]]]
                    ],
                    [cw, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]],
                    [wid, i64, ['if', ['==', cw, 0], -1, [load, i64, ['i64->ptr', cw], 72]]],
                    [
                        me,
                        i64,
                        [
                            'if',
                            [
                                'or',
                                ['<', wid, 0],
                                ['>=', wid, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]
                            ],
                            0,
                            ['+', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0], [shl, wid, 7]]
                        ]
                    ],
                    [i, i64, 0],
                    [t0, i64, 0],
                    [tp, i64, 0],
                    [tick, i64, -1],
                    [now, i64, 0],
                    [bad, i64, 0],
                    [done, i64, 0]
                ],
                [store, i64, ['i64->ptr', ts], 0, 0],
                [store, i64, ['i64->ptr', ts], 8, 20000],
                [
                    while,
                    ['==', done, 0],
                    [
                        'if',
                        ['>=', i, 64],
                        [progn, ['set!', now, [call, "rt_w1s_now_ns"]], ['if', ['==', t0, 0], ['set!', t0, now]]]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['>=', i, 64],
                            [
                                'or',
                                ['==', w, 0],
                                ['==', ['load-acq', i64, ['i64->ptr', w], 176], 2],
                                ['!=', ['load-acq', i64, ['i64->ptr', w], 144], tick]
                            ]
                        ],
                        [
                            progn,
                            ['set!', tp, now],
                            ['if', ['!=', w, 0], ['set!', tick, ['load-acq', i64, ['i64->ptr', w], 144]]]
                        ]
                    ],
                    ['call-void', "rt_spin_lock", sb],
                    [
                        'let*',
                        [
                            [on, i64, ['if', ['==', [load, i64, ['i64->ptr', sb], 48], r], 1, 0]],
                            [ack, i64, ['if', ['!=', on, 0], ['load-acq', i64, ['i64->ptr', r], 296], 0]]
                        ],
                        [
                            'set!',
                            bad,
                            ['if', ['and', ['!=', on, 0], ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0]], 1, 0]
                        ],
                        [
                            'set!',
                            done,
                            [
                                'if',
                                [
                                    'or',
                                    ['==', on, 0],
                                    ['!=', bad, 0],
                                    ['>=', ['-', ack, tk], 0],
                                    ['==', [load, i64, ['i64->ptr', r], 304], ['+', ack, 1]]
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['==', done, 0],
                                ['!=', t0, 0],
                                ['or', ['<', now, t0], ['>', ['-', now, t0], 1000000000], ['>', ['-', now, tp], 50000000]]
                            ],
                            [progn, [store, i64, ['i64->ptr', r], 304, ['+', ack, 1]], ['set!', done, 1]]
                        ]
                    ],
                    ['call-void', "rt_spin_unlock", sb],
                    ['if', ['!=', bad, 0], ['call-void', "rt_acr_uring_retire", sb]],
                    ['if', ['and', ['==', done, 0], ['!=', me, 0]], ['call-void', "rt_acr_uring_close_sync", me, 0, 0]],
                    ['if', ['and', ['==', done, 0], ['<', i, 64]], ['spin-hint']],
                    [
                        'if',
                        ['and', ['==', done, 0], ['>=', i, 64], ['==', ['and', i, 255], 0]],
                        ['call-void', "rt_acr_uring_kick", sb]
                    ],
                    ['if', ['and', ['==', done, 0], ['>=', i, 64]], ['sys-void', nanosleep, ts, 0]],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ]
    ].

%% Return Alien-S v2 routines shared by the sharded reactor threads.
% local
xa_acr_reactor_core_routines() ->
    [
        [
            routine,
            "rt_acr_monotonic_ns",
            [[unused, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 1],
            [
                'let',
                [[now, i64, [call, "rt_w1s_now_ns"]]],
                [
                    'if',
                    ['and', ['>=', now, 0], ['==', [sar, [shl, now, 3], 3], now]],
                    [ret, ['fix-word', [shl, now, 3]]]
                ],
                [ret, ['call-rt', "rt_u64_to_val", ['if', ['<', now, 0], 0, now]]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_shard_ptr",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[hp, i64, [call, "rt_acr_reactor_fdsh_ptr", fd]]],
                [
                    'if',
                    ['!=', hp, 0],
                    [
                        'let',
                        [[h, i64, ['and', ['load-acq', i64, ['i64->ptr', hp], 0], 255]]],
                        [
                            'if',
                            ['>', h, 0],
                            [
                                ret,
                                [
                                    '+',
                                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0],
                                    [shl, ['-', h, 1], 7]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_acr_reactor_default_shard", fd]
        ],
        [
            routine,
            "rt_acr_reactor_default_shard",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [ns, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nshards"]], 0]],
                    [base, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_shard_base"]], 0]]
                ],
                ['if', ['or', ['<=', ns, 0], ['==', base, 0]], [ret, 0]],
                [
                    'let*',
                    [
                        [mask, i64, ['-', ns, 1]],
                        [nfd, i64, ['if', ['<', fd, 0], 0, fd]],
                        [idx, i64, ['if', ['==', ['and', ns, mask], 0], ['and', nfd, mask], [urem, nfd, ns]]]
                    ],
                    [ret, ['+', base, [shl, idx, 7]]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_fdsh_ptr",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', fd, 0], ['>=', fd, 65536]], [ret, 0]],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [ret, ['+', ['+', tbl, 16], [shl, fd, 6]]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_lock_home",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                while,
                ['==', 1, 1],
                [
                    'let',
                    [[sp, i64, [call, "rt_acr_reactor_shard_ptr", fd]]],
                    ['call-void', "rt_spin_lock", sp],
                    ['if', ['==', [call, "rt_acr_reactor_shard_ptr", fd], sp], [ret, sp]],
                    ['call-void', "rt_spin_unlock", sp]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_reactor_rehome",
            [[sp, i64], [fd, i64], [hp, i64], [cell, i64], [want, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[base, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]]],
                [
                    'if',
                    [
                        'or',
                        ['==', base, 0],
                        ['>', want, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]
                    ],
                    [ret, 0]
                ],
                [
                    'if',
                    ['and', ['==', [load, i64, ['i64->ptr', sp], 64], 0], ['!=', [load, i64, ['i64->ptr', sp], 40], 0]],
                    [ret, 0]
                ],
                ['if', ['!=', [load, i64, ['i64->ptr', [call, "rt_acr_reactor_fdwt_ptr", fd]], 0], 0], [ret, 0]],
                [
                    'let*',
                    [
                        [stp, i64, [call, "rt_acr_reactor_fdst_ptr", fd]],
                        [wt, i64, [load, i64, ['i64->ptr', stp], 24]],
                        [st, i64, [zext, i64, [load, i32, ['i64->ptr', stp], 0]]],
                        [r, i64, ['if', ['==', [load, i64, ['i64->ptr', sp], 64], 0], 0, [load, i64, ['i64->ptr', sp], 48]]],
                        [
                            nsb,
                            i64,
                            [
                                'if',
                                ['==', want, 0],
                                [call, "rt_acr_reactor_default_shard", fd],
                                ['+', base, [shl, ['-', want, 1], 7]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['!=', wt, 0], ['!=', want, 0], ['<', [shr, cell, 8], 1]],
                        [progn, ['store-rel', i64, ['i64->ptr', hp], 0, ['+', cell, 256]], [ret, 0]]
                    ],
                    ['if', ['and', ['!=', wt, 0], ['!=', [call, "rt_acr_uring_forget_locked", sp, fd], 0]], [ret, 3]],
                    [
                        'if',
                        ['or', ['!=', wt, 0], ['and', ['!=', r, 0], ['==', ['and', st, 128], 0]]],
                        [
                            progn,
                            [
                                store,
                                i32,
                                ['i64->ptr', stp],
                                0,
                                [
                                    trunc,
                                    i32,
                                    [
                                        'or',
                                        ['and', st, -224],
                                        [
                                            'if',
                                            ['and', ['!=', r, 0], ['!=', [load, i64, ['i64->ptr', r], 296], [load, i64, ['i64->ptr', r], 288]]],
                                            32,
                                            0
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'store-rel',
                                i32,
                                ['i64->ptr', stp],
                                4,
                                [trunc, i32, ['+', [zext, i64, [load, i32, ['i64->ptr', stp], 4]], 1]]
                            ]
                        ]
                    ],
                    ['if', ['!=', wt, 0], [progn, ['store-rel', i64, ['i64->ptr', hp], 0, want], [ret, 1]]],
                    [
                        'if',
                        ['==', ['and', st, 128], 0],
                        [
                            'let',
                            [[nws, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]],
                            [
                                'if',
                                ['or', ['==', want, 0], ['<=', nws, 1]],
                                [progn, ['store-rel', i64, ['i64->ptr', hp], 0, want], [ret, 1]]
                            ],
                            [
                                'store-rel',
                                i64,
                                ['i64->ptr', hp],
                                0,
                                ['+', [urem, [xadd, i64, ['i64->ptr', ['sym-addr', "acr_reactor_home_rr"]], 0, 1], nws], 1]
                            ],
                            [ret, 2]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['!=', want, 0], ['<', [shr, cell, 8], 1]],
                        [progn, ['store-rel', i64, ['i64->ptr', hp], 0, ['+', cell, 256]], [ret, 0]]
                    ],
                    [
                        'let',
                        [[held, i64, 0]],
                        [
                            'if',
                            ['==', want, 0],
                            [progn, ['call-void', "rt_spin_lock", nsb], ['set!', held, 1]],
                            [
                                'let-mv',
                                [['_seen', i64], [ok, b1]],
                                [cas, i64, ['i64->ptr', nsb], 0, 0, 1],
                                ['if', ok, ['set!', held, 1]]
                            ]
                        ],
                        ['if', ['==', held, 0], [ret, 0]],
                        [
                            'let*',
                            [
                                [ev, i64, ['ptr->i64', [alloca, 16]]],
                                [g1, i64, ['and', ['+', [shr, st, 8], 1], 16777215]],
                                [gen, i64, ['if', ['==', g1, 0], 1, g1]],
                                [epfd, i64, [load, i64, ['i64->ptr', nsb], 8]]
                            ],
                            ['call-void', "rt_acr_reactor_pack_ev", ev, 2147491847, ['or', [shl, gen, 32], ['+', fd, 1]]],
                            [
                                'let',
                                [[rc, i64, [call, "rt_acr_sys_epoll_ctl", epfd, 1, fd, ev]]],
                                ['if', ['==', rc, -17], ['set!', rc, [call, "rt_acr_sys_epoll_ctl", epfd, 3, fd, ev]]],
                                ['if', ['<', rc, 0], [progn, ['call-void', "rt_spin_unlock", nsb], [ret, 0]]]
                            ],
                            [call, "rt_acr_sys_epoll_ctl", [load, i64, ['i64->ptr', sp], 8], 2, fd, 0],
                            [store, i32, ['i64->ptr', stp], 0, [trunc, i32, ['or', [shl, gen, 8], ['and', st, 255]]]]
                        ],
                        ['store-rel', i64, ['i64->ptr', hp], 0, want],
                        ['call-void', "rt_spin_unlock", nsb],
                        [ret, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_lock_route",
            [[fd, i64], [persist, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [hp, i64, [call, "rt_acr_reactor_fdsh_ptr", fd]],
                    [
                        cw,
                        i64,
                        ['if', ['!=', persist, 0], [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0], 0]
                    ],
                    [moves, i64, 0]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let*',
                        [
                            [tag, i64, ['if', ['==', hp, 0], 0, ['and', ['load-acq', i64, ['i64->ptr', hp], 0], 255]]],
                            [
                                shs,
                                i64,
                                ['if', ['==', tag, 0], 0, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]]
                            ],
                            [
                                sp,
                                i64,
                                [
                                    'if',
                                    ['==', tag, 0],
                                    [call, "rt_acr_reactor_default_shard", fd],
                                    ['+', shs, [shl, ['-', tag, 1], 7]]
                                ]
                            ]
                        ],
                        ['call-void', "rt_spin_lock", sp],
                        [
                            'let',
                            [[cell, i64, ['if', ['==', hp, 0], 0, ['load-acq', i64, ['i64->ptr', hp], 0]]]],
                            [
                                'if',
                                ['and', ['==', ['and', cell, 255], tag], ['==', [load, i64, ['i64->ptr', sp], 64], tag]],
                                [
                                    progn,
                                    ['if', ['or', ['==', hp, 0], ['>=', moves, 2], ['==', persist, 0]], [ret, sp]],
                                    [
                                        'if',
                                        ['==', cw, 0],
                                        [
                                            'let',
                                            [[workers, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]]],
                                            [
                                                'if',
                                                [
                                                    'and',
                                                    ['==', tag, 1],
                                                    ['!=', workers, 0],
                                                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0], 1],
                                                    ['==', ['load-acq', i64, ['i64->ptr', workers], 176], 0]
                                                ],
                                                [
                                                    'let',
                                                    [[rh, i64, [call, "rt_acr_reactor_rehome", sp, fd, hp, cell, 0]]],
                                                    [
                                                        'if',
                                                        ['!=', rh, 0],
                                                        [
                                                            progn,
                                                            ['call-void', "rt_spin_unlock", sp],
                                                            ['if', ['==', rh, 3], ['call-void', "rt_acr_uring_retire", sp], ['set!', moves, ['+', moves, 1]]],
                                                            [continue]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [ret, sp]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[want, i64, ['+', [load, i64, ['i64->ptr', cw], 72], 1]]],
                                        [
                                            'if',
                                            ['==', want, tag],
                                            [progn, ['if', ['!=', cell, tag], ['store-rel', i64, ['i64->ptr', hp], 0, tag]], [ret, sp]]
                                        ],
                                        [
                                            'let',
                                            [[rh, i64, [call, "rt_acr_reactor_rehome", sp, fd, hp, cell, want]]],
                                            ['if', ['==', rh, 0], [ret, sp]],
                                            [
                                                'if',
                                                ['==', rh, 3],
                                                [progn, ['call-void', "rt_spin_unlock", sp], ['call-void', "rt_acr_uring_retire", sp], [continue]]
                                            ],
                                            ['set!', moves, ['if', ['==', rh, 2], 2, ['+', moves, 1]]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['call-void', "rt_spin_unlock", sp]
                    ]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_reactor_pack_ev",
            [[ev_ptr, i64], [ev_mask, i64], [data_val, i64]],
            '->',
            nil,
            [attrs, noguard],
            [store, i32, ['i64->ptr', ev_ptr], 0, [trunc, i32, ev_mask]],
            [
                'if',
                ['==', ['arch-id'], 0],
                [store, i64, ['i64->ptr', ev_ptr], 4, data_val],
                [
                    progn,
                    [store, i32, ['i64->ptr', ev_ptr], 4, [trunc, i32, 0]],
                    [store, i64, ['i64->ptr', ev_ptr], 8, data_val]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_fdwt_ptr",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', fd, 0], ['>=', fd, 65536]], [ret, 0]],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [ret, ['+', ['+', tbl, 8], [shl, fd, 6]]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_heap_place",
            [[hp, i64], [i, i64], [dl, i64], [w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[e, i64, ['+', hp, [shl, i, 4]]]],
                [store, i64, ['i64->ptr', e], 0, dl],
                [store, i64, ['i64->ptr', e], 8, w],
                [store, i64, ['i64->ptr', w], 88, ['+', i, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_heap_up",
            [[hp, i64], [i0, i64], [dl, i64], [w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[i, i64, i0]],
                [
                    while,
                    ['>', i, 0],
                    [
                        'let*',
                        [
                            [p, i64, [shr, ['-', i, 1], 1]],
                            [pe, i64, ['+', hp, [shl, p, 4]]],
                            [pdl, i64, [load, i64, ['i64->ptr', pe], 0]]
                        ],
                        ['if', ['<=', pdl, dl], [break]],
                        ['call-void', "rt_acr_reactor_heap_place", hp, i, pdl, [load, i64, ['i64->ptr', pe], 8]],
                        ['set!', i, p]
                    ]
                ],
                ['call-void', "rt_acr_reactor_heap_place", hp, i, dl, w]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_heap_down",
            [[hp, i64], [n, i64], [i0, i64], [dl, i64], [w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[i, i64, i0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[c, i64, ['+', [shl, i, 1], 1]]],
                        ['if', ['>=', c, n], [break]],
                        [
                            'let',
                            [[cdl, i64, [load, i64, ['i64->ptr', ['+', hp, [shl, c, 4]]], 0]]],
                            [
                                'if',
                                ['<', ['+', c, 1], n],
                                [
                                    'let',
                                    [[rdl, i64, [load, i64, ['i64->ptr', ['+', hp, [shl, ['+', c, 1], 4]]], 0]]],
                                    ['if', ['<', rdl, cdl], [progn, ['set!', c, ['+', c, 1]], ['set!', cdl, rdl]]]
                                ]
                            ],
                            ['if', ['<=', dl, cdl], [break]],
                            [
                                'call-void',
                                "rt_acr_reactor_heap_place",
                                hp,
                                i,
                                cdl,
                                [load, i64, ['i64->ptr', ['+', hp, [shl, c, 4]]], 8]
                            ],
                            ['set!', i, c]
                        ]
                    ]
                ],
                ['call-void', "rt_acr_reactor_heap_place", hp, i, dl, w]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_heap_push",
            [[sb, i64], [w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [n, i64, [load, i64, ['i64->ptr', sb], 104]],
                    [cap, i64, [load, i64, ['i64->ptr', sb], 112]],
                    [hp, i64, [load, i64, ['i64->ptr', sb], 96]]
                ],
                [
                    'if',
                    ['>=', n, cap],
                    [
                        'let',
                        [[ncap, i64, ['if', ['==', cap, 0], 256, [shl, cap, 1]]]],
                        ['if', ['>', ncap, 268435456], [ret, -12]],
                        [
                            'let',
                            [[nb, i64, [sys, mmap, 0, [shl, ncap, 4], 3, 34, -1, 0]]],
                            ['if', ['or', ['<=', nb, 0], ['u>', nb, -4096]], [ret, -12]],
                            ['if', ['>', n, 0], [memcpy, ['i64->ptr', nb], ['i64->ptr', hp], [shl, n, 4]]],
                            ['if', ['!=', hp, 0], ['sys-void', munmap, hp, [shl, cap, 4]]],
                            [store, i64, ['i64->ptr', sb], 96, nb],
                            [store, i64, ['i64->ptr', sb], 112, ncap],
                            ['set!', hp, nb]
                        ]
                    ]
                ],
                [store, i64, ['i64->ptr', sb], 104, ['+', n, 1]],
                ['call-void', "rt_acr_reactor_heap_up", hp, n, [load, i64, ['i64->ptr', w], 32], w],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_heap_remove",
            [[sb, i64], [w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [hi, i64, [load, i64, ['i64->ptr', w], 88]],
                    [cnt, i64, [load, i64, ['i64->ptr', sb], 104]],
                    [hp, i64, [load, i64, ['i64->ptr', sb], 96]]
                ],
                [store, i64, ['i64->ptr', w], 88, 0],
                ['if', ['or', ['<=', hi, 0], ['>', hi, cnt]], [ret]],
                ['if', ['!=', [load, i64, ['i64->ptr', ['+', hp, [shl, ['-', hi, 1], 4]]], 8], w], [ret]],
                [
                    'let',
                    [[i, i64, ['-', hi, 1]], [n, i64, ['-', cnt, 1]]],
                    [store, i64, ['i64->ptr', sb], 104, n],
                    [
                        'if',
                        ['==', n, 0],
                        [
                            'let',
                            [[hint, i64, ['if', ['==', [load, i64, ['i64->ptr', sb], 64], 0], 32, 40]]],
                            ['store-rel', i64, ['i64->ptr', ['+', sb, hint]], 0, 0]
                        ]
                    ],
                    ['if', ['==', i, n], [ret]],
                    [
                        'let*',
                        [
                            [le, i64, ['+', hp, [shl, n, 4]]],
                            [ldl, i64, [load, i64, ['i64->ptr', le], 0]],
                            [lw, i64, [load, i64, ['i64->ptr', le], 8]]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['>', i, 0],
                                ['<', ldl, [load, i64, ['i64->ptr', ['+', hp, [shl, [shr, ['-', i, 1], 1], 4]]], 0]]
                            ],
                            ['call-void', "rt_acr_reactor_heap_up", hp, i, ldl, lw],
                            ['call-void', "rt_acr_reactor_heap_down", hp, n, i, ldl, lw]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_link_locked",
            [[whd, i64], [w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[old_hd, i64, [load, i64, ['i64->ptr', whd], 0]]],
                [store, i64, ['i64->ptr', w], 0, old_hd],
                [store, i64, ['i64->ptr', w], 8, 0],
                ['if', ['!=', old_hd, 0], [store, i64, ['i64->ptr', old_hd], 8, w]],
                [store, i64, ['i64->ptr', whd], 0, w],
                [store, i64, ['i64->ptr', w], 120, 0],
                [store, i64, ['i64->ptr', w], 128, 0],
                [
                    'let',
                    [[wp, i64, [call, "rt_acr_reactor_fdwt_ptr", [load, i64, ['i64->ptr', w], 16]]]],
                    [
                        'if',
                        ['!=', wp, 0],
                        [
                            'let',
                            [[fh, i64, [load, i64, ['i64->ptr', wp], 0]]],
                            [store, i64, ['i64->ptr', w], 120, fh],
                            ['if', ['!=', fh, 0], [store, i64, ['i64->ptr', fh], 128, w]],
                            [store, i64, ['i64->ptr', wp], 0, w]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [[sb, i64, ['-', whd, 24]], [owner, i64, [load, i64, ['i64->ptr', sb], 64]]],
                [
                    'if',
                    ['!=', owner, 0],
                    [
                        'let',
                        [[cw, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]]],
                        [
                            'if',
                            ['and', ['!=', cw, 0], ['==', ['+', [load, i64, ['i64->ptr', cw], 72], 1], owner]],
                            ['store-rel', i64, ['i64->ptr', sb], 32, ['+', [load, i64, ['i64->ptr', sb], 32], 1]],
                            [xadd, i64, ['i64->ptr', sb], 32, 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_unlink_locked",
            [[whd, i64], [w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['!=', [load, i64, ['i64->ptr', w], 88], 0],
                ['call-void', "rt_acr_reactor_heap_remove", ['-', whd, 24], w]
            ],
            [
                'let',
                [
                    [nxt, i64, [load, i64, ['i64->ptr', w], 0]],
                    [prv, i64, [load, i64, ['i64->ptr', w], 8]],
                    [wp, i64, [call, "rt_acr_reactor_fdwt_ptr", [load, i64, ['i64->ptr', w], 16]]]
                ],
                [
                    'if',
                    ['!=', prv, 0],
                    [store, i64, ['i64->ptr', prv], 0, nxt],
                    [store, i64, ['i64->ptr', whd], 0, nxt]
                ],
                ['if', ['!=', nxt, 0], [store, i64, ['i64->ptr', nxt], 8, prv]],
                [
                    'if',
                    ['!=', wp, 0],
                    [
                        'let',
                        [[fn, i64, [load, i64, ['i64->ptr', w], 120]], [fp, i64, [load, i64, ['i64->ptr', w], 128]]],
                        [
                            'if',
                            ['!=', fp, 0],
                            [store, i64, ['i64->ptr', fp], 120, fn],
                            ['if', ['==', [load, i64, ['i64->ptr', wp], 0], w], [store, i64, ['i64->ptr', wp], 0, fn]]
                        ],
                        ['if', ['!=', fn, 0], [store, i64, ['i64->ptr', fn], 128, fp]]
                    ]
                ],
                [store, i64, ['i64->ptr', w], 0, 0],
                [store, i64, ['i64->ptr', w], 8, 0],
                [store, i64, ['i64->ptr', w], 120, 0],
                [store, i64, ['i64->ptr', w], 128, 0],
                [
                    'let',
                    [[sb, i64, ['-', whd, 24]]],
                    [
                        'if',
                        ['!=', [load, i64, ['i64->ptr', sb], 64], 0],
                        [
                            'let',
                            [
                                [ring, i64, [load, i64, ['i64->ptr', sb], 48]],
                                [remaining, i64, ['-', [load, i64, ['i64->ptr', sb], 32], 1]]
                            ],
                            [
                                'if',
                                ['and', ['!=', ring, 0], ['==', [load, i64, ['i64->ptr', ring], 280], w]],
                                [store, i64, ['i64->ptr', ring], 280, nxt]
                            ],
                            ['if', ['==', remaining, 0], ['store-rel', i64, ['i64->ptr', sb], 80, 0]],
                            ['store-rel', i64, ['i64->ptr', sb], 32, remaining]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_fd_iter",
            [[whd, i64], [fd, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [[wp, i64, [call, "rt_acr_reactor_fdwt_ptr", fd]]],
                ['if', ['==', wp, 0], [ret, [load, i64, ['i64->ptr', whd], 0], 0]],
                [ret, [load, i64, ['i64->ptr', wp], 0], 120]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_rearm_or_del_locked",
            [[whd, i64], [epfd, i64], [fd, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let-mv',
                [[c0, i64], [noff, i64]],
                [call, "rt_acr_reactor_fd_iter", whd, fd],
                [
                    'let',
                    [[cur, i64, c0], [mask, i64, 0], [rep, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'if',
                            [
                                'and',
                                ['==', [load, i64, ['i64->ptr', cur], 16], fd],
                                ['==', [load, i64, ['i64->ptr', cur], 112], 0]
                            ],
                            [
                                progn,
                                ['set!', mask, ['or', mask, [load, i64, ['i64->ptr', cur], 24]]],
                                ['if', ['==', rep, 0], ['set!', rep, cur]]
                            ]
                        ],
                        ['set!', cur, [load, i64, ['i64->ptr', ['+', cur, noff]], 0]]
                    ],
                    [
                        'if',
                        ['==', rep, 0],
                        [call, "rt_acr_sys_epoll_ctl", epfd, 2, fd, 0],
                        [
                            'let',
                            [[ev_i, i64, ['ptr->i64', [alloca, 16]]]],
                            [
                                'call-void',
                                "rt_acr_reactor_pack_ev",
                                ev_i,
                                ['or', mask, 1073741824],
                                ['or', [shl, [load, i64, ['i64->ptr', rep], 136], 32], ['+', fd, 1]]
                            ],
                            [
                                'let',
                                [[rc, i64, [call, "rt_acr_sys_epoll_ctl", epfd, 3, fd, ev_i]]],
                                ['if', ['==', rc, -2], [call, "rt_acr_sys_epoll_ctl", epfd, 1, fd, ev_i]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_fdst_ptr",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', fd, 0], ['>=', fd, 65536]], [ret, 0]],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [ret, ['+', tbl, [shl, fd, 6]]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_fdep_ptr",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', fd, 0], ['>=', fd, 65536]], [ret, 0]],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [ret, ['+', ['+', tbl, 4], [shl, fd, 6]]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_fd_et_locked",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[sp, i64, [call, "rt_acr_reactor_fdst_ptr", fd]]],
                ['if', ['==', sp, 0], [ret, 0]],
                [ret, ['if', ['!=', ['and', [zext, i64, [load, i32, ['i64->ptr', sp], 0]], 128], 0], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wake_list",
            [[wake_head, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cur, i64, wake_head]],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [act, i64, [load, i64, ['i64->ptr', cur], 40]]],
                        [xadd, i64, ['i64->ptr', act], 208, 1],
                        ['store-rel', i64, ['i64->ptr', cur], 56, 1],
                        ['call-void', "rt_acr_wake_from_io", act],
                        ['call-void', "rt_acr_desc_release", act],
                        ['set!', cur, nxt]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_timeout_ns",
            [[dl, i64], [now, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', dl, 0], [ret, -1]],
            ['if', ['or', ['<', now, 0], ['<=', dl, now]], [ret, 0]],
            ['let', [[d, i64, ['-', dl, now]]], [ret, ['if', ['>=', d, 1000000000], 1000000000, d]]]
        ],
        [
            routine,
            "rt_acr_reactor_epoll_wait",
            [[epfd, i64], [buf, i64], [ns, i64], [ts, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    android,
                    ['if', ['<=', ns, 0], [tailcall, "rt_acr_sys_epoll_pwait", epfd, buf, 64, ns, 0, 8]],
                    [tailcall, "rt_acr_sys_epoll_pwait", epfd, buf, 64, [sdiv, ['+', ns, 999999], 1000000], 0, 8]
                ],
                [
                    portable,
                    ['if', ['<=', ns, 0], [tailcall, "rt_acr_sys_epoll_pwait", epfd, buf, 64, ns, 0, 8]],
                    [
                        'let',
                        [[disabled, i64, ['sym-addr', "acr_reactor_no_pwait2"]]],
                        [
                            'if',
                            ['==', ['load-acq', i64, ['i64->ptr', disabled], 0], 0],
                            [
                                'let',
                                [[sec, i64, ['if', ['>=', ns, 1000000000], 1, 0]]],
                                [store, i64, ['i64->ptr', ts], 0, sec],
                                [store, i64, ['i64->ptr', ts], 8, ['-', ns, ['*', sec, 1000000000]]],
                                [
                                    'let',
                                    [[rc, i64, [call, "rt_acr_sys_epoll_pwait2", epfd, buf, 64, ts, 0, 8]]],
                                    ['if', ['and', ['!=', rc, -38], ['!=', rc, -1], ['!=', rc, -13]], [ret, rc]],
                                    ['store-rel', i64, ['i64->ptr', disabled], 0, 1]
                                ]
                            ]
                        ]
                    ],
                    [tailcall, "rt_acr_sys_epoll_pwait", epfd, buf, 64, [sdiv, ['+', ns, 999999], 1000000], 0, 8]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_poll_shard_ex",
            [[w, i64], [sid, i64], [blocking, i64], [timer_dl, i64], [take_first, i64], [out_act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]]],
                ['if', ['==', shs, 0], [ret]],
                [
                    'let',
                    [[nsh, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]],
                    ['if', ['or', ['<', sid, 0], ['>=', sid, nsh]], [ret]],
                    [
                        'let',
                        [[sh, i64, ['+', shs, [shl, sid, 7]]]],
                        [
                            'if',
                            [
                                'and',
                                ['<=', ['load-acq', i64, ['i64->ptr', sh], 32], 0],
                                ['==', ['load-acq', i64, ['i64->ptr', sh], 48], 0]
                            ],
                            [ret]
                        ],
                        [
                            'let',
                            [[held, i64, 0]],
                            [
                                while,
                                ['==', held, 0],
                                [
                                    'let-mv',
                                    [['_old', i64], [ok, b1]],
                                    [cas, i64, ['i64->ptr', sh], 88, 0, 1],
                                    ['if', ok, ['set!', held, 1], ['if', ['==', blocking, 0], [ret], ['spin-hint']]]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [first_act, i64, 0],
                                [ndl, i64, ['load-acq', i64, ['i64->ptr', sh], 40]],
                                [
                                    now,
                                    i64,
                                    [
                                        'if',
                                        ['or', ['!=', ndl, 0], ['and', ['!=', blocking, 0], ['>', timer_dl, 0]]],
                                        [call, "rt_w1s_now_ns"],
                                        0
                                    ]
                                ],
                                [ns, i64, 0],
                                [do_wait, i64, 1]
                            ],
                            [
                                while,
                                ['and', ['!=', ndl, 0], ['or', ['<', now, 0], ['>=', now, ndl]]],
                                ['call-void', "rt_spin_lock", sh],
                                [
                                    'let-mv',
                                    [[next, i64], [wake, i64]],
                                    [call, "rt_acr_reactor_expire_locked", sh, ['if', ['<', now, 0], 9223372036854775807, now], 0],
                                    ['call-void', "rt_spin_unlock", sh],
                                    ['set!', ndl, next],
                                    [
                                        'if',
                                        ['!=', wake, 0],
                                        [
                                            'let',
                                            [
                                                [
                                                    first,
                                                    i64,
                                                    [call, "rt_acr_wake_batch_on_worker", w, wake, ['if', ['==', first_act, 0], take_first, 0]]
                                                ]
                                            ],
                                            ['if', ['!=', first, 0], ['set!', first_act, first]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['==', first_act, 0], ['!=', do_wait, 0], ['!=', blocking, 0]],
                                [
                                    'let',
                                    [
                                        [
                                            early,
                                            i64,
                                            ['if', ['and', ['>', timer_dl, 0], ['or', ['==', ndl, 0], ['<', timer_dl, ndl]]], timer_dl, ndl]
                                        ]
                                    ],
                                    ['set!', ns, [call, "rt_acr_reactor_timeout_ns", early, now]],
                                    [
                                        xchg,
                                        i64,
                                        ['i64->ptr', sh],
                                        72,
                                        ['if', ['<', ns, 0], 0, ['+', now, ['*', [sdiv, ['+', ns, 999999], 1000000], 1000000]]]
                                    ],
                                    [
                                        'let',
                                        [[ndl2, i64, ['load-acq', i64, ['i64->ptr', sh], 40]]],
                                        [
                                            'if',
                                            ['and', ['!=', ndl2, 0], ['or', ['==', early, 0], ['<', ndl2, early]]],
                                            [
                                                progn,
                                                ['if', ['==', now, 0], ['set!', now, [call, "rt_w1s_now_ns"]]],
                                                ['set!', ns, [call, "rt_acr_reactor_timeout_ns", ndl2, now]],
                                                [xchg, i64, ['i64->ptr', sh], 72, ['+', now, ['*', [sdiv, ['+', ns, 999999], 1000000], 1000000]]]
                                            ]
                                        ]
                                    ],
                                    ['if', ['!=', ['load-acq', i64, ['i64->ptr', w], 176], 2], ['set!', do_wait, 0]]
                                ]
                            ],
                            [
                                'let',
                                [[ring, i64, [load, i64, ['i64->ptr', sh], 48]]],
                                [
                                    'if',
                                    ['and', ['!=', ring, 0], ['==', first_act, 0], ['!=', do_wait, 0]],
                                    [
                                        'let*',
                                        [
                                            [own, i64, ['if', ['==', sid, [load, i64, ['i64->ptr', w], 72]], 1, 0]],
                                            [wake, i64, [call, "rt_acr_uring_inline_poll", sh, ring, ns, own]]
                                        ],
                                        [
                                            'if',
                                            ['!=', wake, 0],
                                            ['set!', first_act, [call, "rt_acr_wake_batch_on_worker", w, wake, take_first]]
                                        ],
                                        ['set!', do_wait, 0]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['==', first_act, 0], ['!=', do_wait, 0]],
                                [
                                    'let*',
                                    [
                                        [ev_buf, i64, ['ptr->i64', [alloca, 1024]]],
                                        [ts, i64, ['ptr->i64', [alloca, 16]]],
                                        [n, i64, [call, "rt_acr_reactor_epoll_wait", [load, i64, ['i64->ptr', sh], 8], ev_buf, ns, ts]]
                                    ],
                                    [
                                        'if',
                                        ['>', n, 0],
                                        [
                                            progn,
                                            ['call-void', "rt_spin_lock", sh],
                                            [
                                                'let-mv',
                                                [[wake, i64], [info, i64]],
                                                [call, "rt_acr_reactor_dispatch_locked", sh, ev_buf, n, 0],
                                                ['call-void', "rt_spin_unlock", sh],
                                                [
                                                    'if',
                                                    ['and', ['!=', ['and', info, 1], 0], ['==', sid, [load, i64, ['i64->ptr', w], 72]]],
                                                    ['call-void', "rt_acr_reactor_evfd_drain", sh]
                                                ],
                                                [
                                                    'if',
                                                    ['!=', wake, 0],
                                                    ['set!', first_act, [call, "rt_acr_wake_batch_on_worker", w, wake, take_first]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['if', ['!=', blocking, 0], ['store-rel', i64, ['i64->ptr', sh], 72, 0]],
                            ['store-rel', i64, ['i64->ptr', sh], 88, 0],
                            ['if', ['!=', out_act, 0], [store, i64, ['i64->ptr', out_act], 0, first_act]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_poll_shard",
            [[w, i64], [blocking, i64], [timer_dl, i64], [take_first, i64], [out_act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                tailcall,
                "rt_acr_reactor_poll_shard_ex",
                w,
                [load, i64, ['i64->ptr', w], 72],
                blocking,
                timer_dl,
                take_first,
                out_act
            ]
        ],
        [
            routine,
            "rt_acr_reactor_peer_stalled",
            [[w, i64], [sid, i64], [own, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [snap, i64, ['+', ['+', [load, i64, ['i64->ptr', w], 48], 125440], [shl, ['and', sid, 63], 4]]],
                    [tk, i64, ['load-acq', i64, ['i64->ptr', own], 144]]
                ],
                [
                    'if',
                    ['!=', tk, [load, i64, ['i64->ptr', snap], 0]],
                    [progn, [store, i64, ['i64->ptr', snap], 0, tk], [store, i64, ['i64->ptr', snap], 8, 0], [ret, 0]]
                ],
                [
                    'let',
                    [[now, i64, [call, "rt_w1s_now_ns"]], [t0, i64, [load, i64, ['i64->ptr', snap], 8]]],
                    [
                        'if',
                        ['==', t0, 0],
                        [progn, [store, i64, ['i64->ptr', snap], 8, ['if', ['<=', now, 0], 1, now]], [ret, 0]]
                    ],
                    [ret, ['if', ['or', ['<', now, t0], ['>=', ['-', now, t0], 200000]], 1, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_steal_poll_peers",
            [[w, i64], [take_first, i64], [out_act, i64], [out_dl, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]],
                    [nsh, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]],
                    [warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]],
                    [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]]
                ],
                ['if', ['or', ['==', shs, 0], ['<=', nsh, 1], ['==', warr, 0], ['<=', nw, 1]], [ret]],
                [
                    'let',
                    [
                        [wid, i64, [load, i64, ['i64->ptr', w], 72]],
                        [lim, i64, ['if', ['<', nsh, nw], nsh, nw]],
                        [now_p, i64, 0],
                        [sid, i64, 0]
                    ],
                    [
                        while,
                        ['<', sid, lim],
                        [
                            'if',
                            ['!=', sid, wid],
                            [
                                'let',
                                [[sh, i64, ['+', shs, [shl, sid, 7]]]],
                                [
                                    'if',
                                    ['>', ['load-acq', i64, ['i64->ptr', sh], 32], 0],
                                    [
                                        'let',
                                        [[own, i64, ['+', warr, ['*', sid, 192]]]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['!=', ['load-acq', i64, ['i64->ptr', own], 176], 2],
                                                ['!=', [call, "rt_acr_reactor_peer_stalled", w, sid, own], 0]
                                            ],
                                            [
                                                progn,
                                                ['call-void', "rt_acr_reactor_poll_shard_ex", w, sid, 0, 0, take_first, out_act],
                                                ['if', ['and', ['!=', out_act, 0], ['!=', [load, i64, ['i64->ptr', out_act], 0], 0]], [ret]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['!=', out_dl, 0],
                                                ['>', ['load-acq', i64, ['i64->ptr', sh], 32], 0],
                                                [
                                                    'or',
                                                    ['!=', ['load-acq', i64, ['i64->ptr', own], 176], 2],
                                                    ['!=', ['load-acq', i64, ['i64->ptr', sh], 80], 0]
                                                ]
                                            ],
                                            [
                                                progn,
                                                ['if', ['==', now_p, 0], ['set!', now_p, [call, "rt_w1s_now_ns"]]],
                                                [
                                                    'if',
                                                    ['>', now_p, 0],
                                                    [
                                                        'let*',
                                                        [
                                                            [sdl, i64, ['load-acq', i64, ['i64->ptr', sh], 40]],
                                                            [cap_dl, i64, ['+', now_p, 2000000]],
                                                            [want, i64, ['if', ['and', ['>', sdl, now_p], ['<', sdl, cap_dl]], sdl, cap_dl]],
                                                            [cur_d, i64, [load, i64, ['i64->ptr', out_dl], 0]]
                                                        ],
                                                        ['if', ['or', ['==', cur_d, 0], ['<', want, cur_d]], [store, i64, ['i64->ptr', out_dl], 0, want]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', sid, ['+', sid, 1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_del_fd",
            [[fd, i64], [sync, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret]],
            [
                'let*',
                [
                    [sp, i64, [call, "rt_acr_reactor_lock_home", fd]],
                    [epfd, i64, ['load-acq', i64, ['i64->ptr', sp], 8]]
                ],
                [
                    'let',
                    [
                        [whd, i64, ['+', sp, 24]],
                        [wake_head, i64, 0],
                        [moved, i64, 0],
                        [
                            ring,
                            i64,
                            ['if', ['==', [load, i64, ['i64->ptr', sp], 64], 0], 0, [load, i64, ['i64->ptr', sp], 48]]
                        ],
                        [
                            retire,
                            i64,
                            [
                                'if',
                                ['and', ['!=', [load, i64, ['i64->ptr', sp], 64], 0], ['!=', [load, i64, ['i64->ptr', sp], 48], 0]],
                                [call, "rt_acr_uring_forget_locked", sp, fd],
                                0
                            ]
                        ]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['==', retire, 0],
                            ['!=', ring, 0],
                            ['!=', ['load-acq', i64, ['i64->ptr', ring], 392], 0],
                            ['!=', [load, i64, ['i64->ptr', ring], 232], 0],
                            ['!=', [call, "rt_acr_uring_local_p", sp], 0]
                        ],
                        ['if', ['==', [call, "rt_acr_uring_submit_locked", sp, ring], 0], ['set!', retire, 1]]
                    ],
                    [call, "rt_acr_sys_epoll_ctl", epfd, 2, fd, 0],
                    [
                        'let*',
                        [
                            [stp, i64, [call, "rt_acr_reactor_fdst_ptr", fd]],
                            [st, i64, ['if', ['==', stp, 0], 0, [zext, i64, [load, i32, ['i64->ptr', stp], 0]]]]
                        ],
                        ['set!', moved, ['and', st, 32]],
                        ['if', ['!=', stp, 0], [store, i32, ['i64->ptr', stp], 0, [trunc, i32, ['and', st, -256]]]]
                    ],
                    [
                        'let-mv',
                        [[c0, i64], [noff, i64]],
                        [call, "rt_acr_reactor_fd_iter", whd, fd],
                        [
                            'let',
                            [[cur, i64, c0]],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [[nxt, i64, [load, i64, ['i64->ptr', ['+', cur, noff]], 0]]],
                                    [
                                        'if',
                                        ['==', [load, i64, ['i64->ptr', cur], 16], fd],
                                        [
                                            progn,
                                            ['call-void', "rt_acr_reactor_unlink_locked", whd, cur],
                                            [
                                                'if',
                                                ['==', [load, i64, ['i64->ptr', cur], 112], 1],
                                                ['call-void', "rt_acr_uring_cancel_locked", sp, cur, -9],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', cur], 48, -9],
                                                    [store, i64, ['i64->ptr', cur], 0, wake_head],
                                                    ['set!', wake_head, cur]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[hp, i64, [call, "rt_acr_reactor_fdsh_ptr", fd]]],
                        ['if', ['!=', hp, 0], ['store-rel', i64, ['i64->ptr', hp], 0, 0]]
                    ],
                    ['call-void', "rt_spin_unlock", sp],
                    ['if', ['!=', retire, 0], ['call-void', "rt_acr_uring_retire", sp]],
                    ['if', ['!=', wake_head, 0], ['call-void', "rt_acr_reactor_wake_list", wake_head]],
                    [
                        'if',
                        ['and', ['!=', sync, 0], ['or', ['!=', ring, 0], ['!=', moved, 0]]],
                        ['call-void', "rt_acr_uring_close_sync", sp, moved, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_cancel_where",
            [[off, i64], [key, i64], [res, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret]],
            [
                'let',
                [
                    [ns, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nshards"]], 0]],
                    [base, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_shard_base"]], 0]],
                    [si, i64, 0]
                ],
                [
                    'if',
                    ['and', ['>', ns, 0], ['!=', base, 0]],
                    [
                        while,
                        ['<', si, ns],
                        [
                            'let*',
                            [
                                [sb, i64, ['+', base, [shl, si, 7]]],
                                [rlk, i64, sb],
                                [epfd, i64, ['load-acq', i64, ['i64->ptr', sb], 8]],
                                [whd, i64, ['+', sb, 24]],
                                [wake_head, i64, 0]
                            ],
                            ['call-void', "rt_spin_lock", rlk],
                            [
                                'let',
                                [[cur, i64, [load, i64, ['i64->ptr', whd], 0]]],
                                [
                                    while,
                                    ['!=', cur, 0],
                                    [
                                        'let',
                                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                        [
                                            'if',
                                            [
                                                'or',
                                                ['==', [load, i64, ['i64->ptr', ['+', cur, off]], 0], key],
                                                ['and', ['==', off, 64], ['==', [load, i64, ['i64->ptr', cur], 80], key]]
                                            ],
                                            [
                                                'let',
                                                [[wfd, i64, [load, i64, ['i64->ptr', cur], 16]]],
                                                ['call-void', "rt_acr_reactor_unlink_locked", whd, cur],
                                                [
                                                    'if',
                                                    ['!=', [load, i64, ['i64->ptr', cur], 112], 0],
                                                    ['call-void', "rt_acr_uring_cancel_locked", sb, cur, res],
                                                    [
                                                        progn,
                                                        [
                                                            'if',
                                                            ['==', [call, "rt_acr_reactor_fd_et_locked", wfd], 0],
                                                            ['call-void', "rt_acr_reactor_rearm_or_del_locked", whd, epfd, wfd]
                                                        ],
                                                        [store, i64, ['i64->ptr', cur], 48, res],
                                                        [store, i64, ['i64->ptr', cur], 0, wake_head],
                                                        ['set!', wake_head, cur]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['set!', cur, nxt]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_spin_unlock", rlk],
                            ['if', ['!=', wake_head, 0], ['call-void', "rt_acr_reactor_wake_list", wake_head]]
                        ],
                        ['set!', si, ['+', si, 1]]
                    ]
                ]
            ],
            [
                'let',
                [
                    [wshs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]],
                    [nwsh, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', wshs, 0], ['>', nwsh, 0]],
                    [
                        'let',
                        [[ws, i64, 0]],
                        [
                            while,
                            ['<', ws, nwsh],
                            [
                                'let',
                                [[sh, i64, ['+', wshs, [shl, ws, 7]]], [wh2, i64, 0], [retire, i64, 0]],
                                ['call-void', "rt_spin_lock", sh],
                                [
                                    'let*',
                                    [[swhd, i64, ['+', sh, 24]], [cur, i64, [load, i64, ['i64->ptr', swhd], 0]]],
                                    [
                                        while,
                                        ['!=', cur, 0],
                                        [
                                            'let',
                                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                            [
                                                'if',
                                                [
                                                    'or',
                                                    ['==', [load, i64, ['i64->ptr', ['+', cur, off]], 0], key],
                                                    ['and', ['==', off, 64], ['==', [load, i64, ['i64->ptr', cur], 80], key]]
                                                ],
                                                [
                                                    progn,
                                                    ['call-void', "rt_acr_reactor_unlink_locked", swhd, cur],
                                                    [
                                                        'if',
                                                        ['==', [load, i64, ['i64->ptr', cur], 112], 2],
                                                        [
                                                            'let*',
                                                            [[fd, i64, [load, i64, ['i64->ptr', cur], 16]], [sp, i64, [call, "rt_acr_reactor_fdst_ptr", fd]]],
                                                            [
                                                                'if',
                                                                ['and', ['==', off, 40], ['==', [load, i64, ['i64->ptr', sp], 8], 0]],
                                                                ['set!', retire, ['or', retire, [call, "rt_acr_uring_forget_locked", sh, fd]]],
                                                                ['call-void', "rt_acr_uring_writer_left_locked", sh, cur]
                                                            ]
                                                        ]
                                                    ],
                                                    [store, i64, ['i64->ptr', cur], 48, res],
                                                    [store, i64, ['i64->ptr', cur], 0, wh2],
                                                    ['set!', wh2, cur]
                                                ]
                                            ],
                                            ['set!', cur, nxt]
                                        ]
                                    ]
                                ],
                                ['call-void', "rt_spin_unlock", sh],
                                ['if', ['!=', retire, 0], ['call-void', "rt_acr_uring_retire", sh]],
                                ['if', ['!=', wh2, 0], ['call-void', "rt_acr_reactor_wake_list", wh2]]
                            ],
                            ['set!', ws, ['+', ws, 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_cancel_key",
            [[close_key, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['!=', close_key, 0], ['call-void', "rt_acr_reactor_cancel_where", 64, close_key, -9]]
        ],
        [
            routine,
            "rt_acr_reactor_cancel_key_fd",
            [[close_key, i64], [fd, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', close_key, 0], [ret]],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret]],
            [
                'let',
                [[wp, i64, [call, "rt_acr_reactor_fdwt_ptr", fd]]],
                [
                    'if',
                    ['==', wp, 0],
                    [progn, ['call-void', "rt_acr_reactor_cancel_where", 64, close_key, -9], [ret]]
                ],
                [
                    'let*',
                    [
                        [sp, i64, [call, "rt_acr_reactor_lock_home", fd]],
                        [rlk, i64, sp],
                        [epfd, i64, ['load-acq', i64, ['i64->ptr', sp], 8]],
                        [whd, i64, ['+', sp, 24]],
                        [wake_head, i64, 0],
                        [hit, i64, 0],
                        [cur, i64, 0]
                    ],
                    ['set!', cur, [load, i64, ['i64->ptr', wp], 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 120]]],
                            [
                                'if',
                                [
                                    'or',
                                    ['==', [load, i64, ['i64->ptr', cur], 64], close_key],
                                    ['==', [load, i64, ['i64->ptr', cur], 80], close_key]
                                ],
                                [
                                    progn,
                                    ['call-void', "rt_acr_reactor_unlink_locked", whd, cur],
                                    [
                                        'if',
                                        ['==', [load, i64, ['i64->ptr', cur], 112], 2],
                                        ['call-void', "rt_acr_uring_writer_left_locked", sp, cur]
                                    ],
                                    [
                                        'if',
                                        ['==', [load, i64, ['i64->ptr', cur], 112], 1],
                                        ['call-void', "rt_acr_uring_cancel_locked", sp, cur, -9],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', cur], 48, -9],
                                            [store, i64, ['i64->ptr', cur], 0, wake_head],
                                            ['set!', wake_head, cur],
                                            ['if', ['==', [load, i64, ['i64->ptr', cur], 112], 0], ['set!', hit, 1]]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', cur, nxt]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['!=', hit, 0], ['==', [call, "rt_acr_reactor_fd_et_locked", fd], 0]],
                        ['call-void', "rt_acr_reactor_rearm_or_del_locked", whd, epfd, fd]
                    ],
                    ['call-void', "rt_spin_unlock", rlk],
                    ['if', ['!=', wake_head, 0], ['call-void', "rt_acr_reactor_wake_list", wake_head]],
                    [fence],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_k2n"]], 0], 0],
                        ['call-void', "rt_acr_reactor_cancel_where", 64, close_key, -9]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_cancel_actor",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['!=', act, 0], ['call-void', "rt_acr_reactor_cancel_where", 40, act, -4]]
        ],
        [
            routine,
            "rt_acr_reactor_expire",
            [[sb, i64], [now, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                while,
                ['==', 1, 1],
                ['call-void', "rt_spin_lock", sb],
                [
                    'let-mv',
                    [[next, i64], [wake, i64]],
                    [call, "rt_acr_reactor_expire_locked", sb, now, 0],
                    ['call-void', "rt_spin_unlock", sb],
                    ['if', ['!=', wake, 0], ['call-void', "rt_acr_reactor_wake_list", wake]],
                    ['if', ['or', ['==', next, 0], ['>', next, now]], [ret, next]]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_reactor_cache_edge_locked",
            [[sp, i64], [rev, i64], [taken, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['!=', ['and', rev, 8219], 0],
                [
                    'let',
                    [[e1, i64, [zext, i64, [load, i32, ['i64->ptr', sp], 4]]]],
                    [
                        'store-rel',
                        i32,
                        ['i64->ptr', sp],
                        4,
                        [
                            trunc,
                            i32,
                            [
                                'or',
                                ['or', ['and', ['+', e1, 1], 2147483647], ['and', e1, 2147483648]],
                                ['if', ['!=', ['and', rev, 8218], 0], 2147483648, 0]
                            ]
                        ]
                    ]
                ]
            ],
            [
                store,
                i32,
                ['i64->ptr', sp],
                0,
                [
                    trunc,
                    i32,
                    [
                        'or',
                        ['or', [zext, i64, [load, i32, ['i64->ptr', sp], 0]], ['if', ['==', taken, 0], ['and', rev, 24], 0]],
                        ['and', ['and', rev, 5], ['xor', taken, -1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_dispatch_locked",
            [[sb, i64], [ev_buf, i64], [n, i64], [wake0, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [
                    [epfd, i64, [load, i64, ['i64->ptr', sb], 8]],
                    [whd, i64, ['+', sb, 24]],
                    [stride, i64, ['if', ['==', ['arch-id'], 0], 12, 16]],
                    [data_off, i64, ['if', ['==', ['arch-id'], 0], 4, 8]],
                    [tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]],
                    [owner, i64, [load, i64, ['i64->ptr', sb], 64]],
                    [w_ready, i64, wake0],
                    [drain, i64, 0],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [ep, i64, ['+', ev_buf, ['*', i, stride]]],
                            [rev, i64, ['and', [zext, i64, [load, i32, ['i64->ptr', ep], 0]], 4294967295]],
                            [dat, i64, [load, i64, ['i64->ptr', ep], data_off]]
                        ],
                        [
                            'if',
                            ['==', dat, 0],
                            ['set!', drain, 1],
                            [
                                'let*',
                                [
                                    [wfd, i64, ['-', ['and', dat, 4294967295], 1]],
                                    [slot, i64, ['if', ['u<', wfd, 65536], ['+', tbl, [shl, wfd, 6]], 0]],
                                    [tag, i64, ['if', ['==', slot, 0], 0, ['and', ['load-acq', i64, ['i64->ptr', slot], 16], 255]]]
                                ],
                                [
                                    'if',
                                    ['and', ['>', dat, 0], ['>=', wfd, 0], ['==', tag, owner]],
                                    [
                                        'let*',
                                        [
                                            [egen, i64, [shr, dat, 32]],
                                            [sp, i64, slot],
                                            [st, i64, ['if', ['==', sp, 0], 0, [zext, i64, [load, i32, ['i64->ptr', sp], 0]]]],
                                            [et, i64, ['and', st, 128]],
                                            [taken, i64, 0]
                                        ],
                                        [
                                            'if',
                                            ['if', ['!=', et, 0], ['==', egen, [shr, st, 8]], ['>=', egen, 1073741824]],
                                            [
                                                'let',
                                                [
                                                    [
                                                        c2,
                                                        i64,
                                                        ['if', ['==', slot, 0], [load, i64, ['i64->ptr', whd], 0], [load, i64, ['i64->ptr', slot], 8]]
                                                    ],
                                                    [noff, i64, ['if', ['==', slot, 0], 0, 120]]
                                                ],
                                                [
                                                    'let',
                                                    [[matched, i64, 0]],
                                                    [
                                                        while,
                                                        ['!=', c2, 0],
                                                        [
                                                            'let',
                                                            [[n2, i64, [load, i64, ['i64->ptr', ['+', c2, noff]], 0]]],
                                                            [
                                                                'if',
                                                                [
                                                                    'and',
                                                                    ['==', [load, i64, ['i64->ptr', c2], 16], wfd],
                                                                    ['==', [load, i64, ['i64->ptr', c2], 112], 0],
                                                                    ['or', ['!=', et, 0], ['==', [load, i64, ['i64->ptr', c2], 136], egen]]
                                                                ],
                                                                [
                                                                    'let',
                                                                    [[em, i64, [load, i64, ['i64->ptr', c2], 24]]],
                                                                    ['set!', matched, 1],
                                                                    [
                                                                        'if',
                                                                        [
                                                                            'or',
                                                                            ['!=', ['and', em, rev], 0],
                                                                            ['!=', ['and', rev, 24], 0],
                                                                            ['and', ['!=', ['and', em, 1], 0], ['!=', ['and', rev, 8192], 0]]
                                                                        ],
                                                                        [
                                                                            progn,
                                                                            ['set!', taken, ['or', taken, em]],
                                                                            ['call-void', "rt_acr_reactor_unlink_locked", whd, c2],
                                                                            [store, i64, ['i64->ptr', c2], 48, rev],
                                                                            [store, i64, ['i64->ptr', c2], 0, w_ready],
                                                                            ['set!', w_ready, c2]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            ['set!', c2, n2]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['!=', et, 0], ['!=', ['and', rev, 8219], 0]],
                                                        [
                                                            'let*',
                                                            [[epp, i64, ['+', slot, 4]], [e1, i64, [zext, i64, [load, i32, ['i64->ptr', epp], 0]]]],
                                                            [
                                                                'store-rel',
                                                                i32,
                                                                ['i64->ptr', epp],
                                                                0,
                                                                [
                                                                    trunc,
                                                                    i32,
                                                                    [
                                                                        'or',
                                                                        ['or', ['and', ['+', e1, 1], 2147483647], ['and', e1, 2147483648]],
                                                                        ['if', ['!=', ['and', rev, 8218], 0], 2147483648, 0]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['!=', et, 0],
                                                        [
                                                            store,
                                                            i32,
                                                            ['i64->ptr', sp],
                                                            0,
                                                            [
                                                                trunc,
                                                                i32,
                                                                [
                                                                    'or',
                                                                    ['or', st, ['if', ['==', taken, 0], ['and', rev, 24], 0]],
                                                                    ['and', ['and', rev, 5], ['xor', taken, -1]]
                                                                ]
                                                            ]
                                                        ],
                                                        ['if', ['!=', matched, 0], ['call-void', "rt_acr_reactor_rearm_or_del_locked", whd, epfd, wfd]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, w_ready, drain]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_dispatch",
            [[sb, i64], [ev_buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['call-void', "rt_spin_lock", sb],
            [
                'let-mv',
                [[wake, i64], [info, i64]],
                [call, "rt_acr_reactor_dispatch_locked", sb, ev_buf, n, 0],
                ['call-void', "rt_spin_unlock", sb],
                ['if', ['!=', wake, 0], ['call-void', "rt_acr_reactor_wake_list", wake]],
                [ret, info]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_entry",
            [[sb, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [epfd, i64, [load, i64, ['i64->ptr', sb], 8]],
                    [ev_buf, i64, ['ptr->i64', [alloca, 1024]]],
                    [ts, i64, ['ptr->i64', [alloca, 16]]],
                    [need_drain, i64, 0],
                    [spin, i64, 0],
                    [rspin, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_rspin"]], 0]]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        impl,
                        [
                            'acr-lib',
                            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_lib_stopping"]], 0], 0], [break]]
                        ]
                    ],
                    [
                        'if',
                        ['!=', need_drain, 0],
                        [progn, ['call-void', "rt_acr_reactor_evfd_drain", sb], ['set!', need_drain, 0]]
                    ],
                    [
                        'let*',
                        [
                            [next, i64, ['load-acq', i64, ['i64->ptr', sb], 32]],
                            [now, i64, ['if', ['==', next, 0], 0, [call, "rt_w1s_now_ns"]]]
                        ],
                        [
                            'if',
                            ['and', ['!=', next, 0], ['or', ['<', now, 0], ['<=', next, now]]],
                            ['set!', next, [call, "rt_acr_reactor_expire", sb, ['if', ['<', now, 0], 9223372036854775807, now]]]
                        ],
                        [
                            'let*',
                            [
                                [ns, i64, ['if', ['>', spin, 0], 0, [call, "rt_acr_reactor_timeout_ns", next, now]]],
                                [n, i64, [call, "rt_acr_reactor_epoll_wait", epfd, ev_buf, ns, ts]]
                            ],
                            [
                                'if',
                                ['and', ['<', n, 0], ['!=', n, -4]],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ts], 0, 0],
                                    [store, i64, ['i64->ptr', ts], 8, 1000000],
                                    ['sys-void', nanosleep, ts, 0]
                                ]
                            ],
                            [
                                'if',
                                ['>', n, 0],
                                [
                                    progn,
                                    ['set!', need_drain, ['and', [call, "rt_acr_reactor_dispatch", sb, ev_buf, n], 1]],
                                    ['set!', spin, rspin]
                                ],
                                ['if', ['>', spin, 0], ['set!', spin, ['-', spin, 1]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_ensure",
            nil,
            '->',
            nil,
            [attrs, noguard],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret]],
            ['call-void', "rt_w2p_enter_multicore"],
            [
                'let',
                [[lk, i64, ['sym-addr', "acr_reactor_init_lock"]]],
                ['call-void', "rt_spin_lock", lk],
                [
                    'if',
                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0],
                    [progn, ['call-void', "rt_spin_unlock", lk], [ret]]
                ],
                [
                    'let*',
                    [
                        [
                            uring_req,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring"]], 19, 0, 0, 1]
                        ],
                        [
                            explicit_n,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_reactors"]], 19, 0, 1, 16]
                        ],
                        [
                            sim_on,
                            i64,
                            [
                                'if',
                                [
                                    'or',
                                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_seed"]], 0], 0],
                                    ['!=', [call, "rt_acr_parse_sim_seed"], 0]
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            inline_ring,
                            i64,
                            [
                                'if',
                                ['and', ['!=', uring_req, 0], ['==', explicit_n, 0], ['==', sim_on, 0]],
                                [call, "rt_acr_uring_choose_mode"],
                                0
                            ]
                        ],
                        [
                            nshards,
                            i64,
                            [
                                'if',
                                ['!=', explicit_n, 0],
                                explicit_n,
                                ['if', ['and', ['!=', uring_req, 0], ['==', inline_ring, 0]], 4, 1]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[shards, i64, [sys, mmap, 0, 4096, 3, 34, -1, 0]]],
                        [
                            'if',
                            ['or', ['<=', shards, 0], ['u>', shards, -4096]],
                            [
                                progn,
                                ['call-void', "rt_spin_unlock", lk],
                                ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                [ret]
                            ]
                        ],
                        [
                            'let',
                            [[fst, i64, [sys, mmap, 0, 4194304, 3, 34, -1, 0]]],
                            [
                                'if',
                                ['or', ['<=', fst, 0], ['u>', fst, -4096]],
                                [
                                    progn,
                                    ['sys-void', munmap, shards, 4096],
                                    ['call-void', "rt_spin_unlock", lk],
                                    ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                    [ret]
                                ]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0, fst],
                            [
                                'let',
                                [
                                    [
                                        rspin_n,
                                        i64,
                                        [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_rspin"]], 23, 0, 0, 4096]
                                    ]
                                ],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_rspin"]], 0, rspin_n]
                            ],
                            [
                                'let',
                                [[si, i64, 0], [ev_i, i64, ['ptr->i64', [alloca, 16]]]],
                                [
                                    while,
                                    ['<', si, nshards],
                                    [
                                        impl,
                                        [
                                            apple,
                                            [
                                                'let*',
                                                [[sb, i64, ['+', shards, [shl, si, 7]]], [epfd, i64, [call, "rt_acr_sys_epoll_create1", 524288]]],
                                                [
                                                    'if',
                                                    ['<', epfd, 0],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_spin_unlock", lk],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                        [ret]
                                                    ]
                                                ],
                                                [store, i64, ['i64->ptr', sb], 8, epfd],
                                                [store, i64, ['i64->ptr', sb], 16, -1]
                                            ]
                                        ],
                                        [
                                            portable,
                                            [
                                                'let*',
                                                [[sb, i64, ['+', shards, [shl, si, 7]]], [epfd, i64, [call, "rt_acr_sys_epoll_create1", 524288]]],
                                                [
                                                    'if',
                                                    ['<', epfd, 0],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_spin_unlock", lk],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                        [ret]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [[evfd, i64, [call, "rt_acr_sys_eventfd2", 0, 526336]]],
                                                    [
                                                        'if',
                                                        ['<', evfd, 0],
                                                        [
                                                            progn,
                                                            ['sys-void', close, epfd],
                                                            ['call-void', "rt_spin_unlock", lk],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                            [ret]
                                                        ]
                                                    ],
                                                    ['call-void', "rt_acr_reactor_pack_ev", ev_i, 1, 0],
                                                    [
                                                        'if',
                                                        ['<', [call, "rt_acr_sys_epoll_ctl", epfd, 1, evfd, ev_i], 0],
                                                        [
                                                            progn,
                                                            ['sys-void', close, evfd],
                                                            ['sys-void', close, epfd],
                                                            ['call-void', "rt_spin_unlock", lk],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                            [ret]
                                                        ]
                                                    ],
                                                    [store, i64, ['i64->ptr', sb], 8, epfd],
                                                    [store, i64, ['i64->ptr', sb], 16, evfd]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', si, ['+', si, 1]]
                                ],
                                [
                                    impl,
                                    [apple, [progn]],
                                    [android, [progn]],
                                    [
                                        portable,
                                        [
                                            'if',
                                            ['and', ['!=', uring_req, 0], ['==', inline_ring, 0]],
                                            ['call-void', "rt_acr_uring_init_shards", shards, nshards]
                                        ]
                                    ]
                                ],
                                ['set!', si, 0],
                                [
                                    while,
                                    ['<', si, nshards],
                                    [
                                        impl,
                                        [
                                            apple,
                                            [
                                                'let',
                                                [
                                                    [sb, i64, ['+', shards, [shl, si, 7]]],
                                                    [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                    [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', tc, 0],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_spin_unlock", lk],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                        [ret]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_reactor_entry"], sb, tc, tid_out], 0],
                                                    [
                                                        progn,
                                                        ['sys-void', munmap, tc, 131072],
                                                        ['call-void', "rt_spin_unlock", lk],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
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
                                                    [sb, i64, ['+', shards, [shl, si, 7]]],
                                                    [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                    [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', tc, 0],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_spin_unlock", lk],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                        [ret]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_reactor_entry"], sb, tc, tid_out], 0],
                                                    [
                                                        progn,
                                                        ['sys-void', munmap, tc, 131072],
                                                        ['call-void', "rt_spin_unlock", lk],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                        [ret]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            portable,
                                            [
                                                'let',
                                                [[sb, i64, ['+', shards, [shl, si, 7]]], [stk, i64, [sys, mmap, 0, 524288, 3, 34, -1, 0]]],
                                                [
                                                    'if',
                                                    ['or', ['<=', stk, 0], ['u>', stk, -4096]],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_spin_unlock", lk],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                        [ret]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['<', [sys, mprotect, stk, 4096, 0], 0],
                                                    [
                                                        progn,
                                                        ['sys-void', munmap, stk, 524288],
                                                        ['call-void', "rt_spin_unlock", lk],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                        [ret]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [[tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, ['+', stk, 65536], 0, 0, 0]]],
                                                    [
                                                        'if',
                                                        ['==', tc, 0],
                                                        [
                                                            progn,
                                                            ['sys-void', munmap, stk, 524288],
                                                            ['call-void', "rt_spin_unlock", lk],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                            [ret]
                                                        ]
                                                    ],
                                                    [
                                                        'let*',
                                                        [
                                                            [ring, i64, [load, i64, ['i64->ptr', sb], 40]],
                                                            [
                                                                entry,
                                                                i64,
                                                                ['if', ['==', ring, 0], ['sym-addr', "rt_acr_reactor_entry"], ['sym-addr', "rt_acr_uring_entry"]]
                                                            ],
                                                            [tid, i64, [call, "rt_clone_thread", entry, sb, ['+', stk, 524272], tc]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['<', tid, 0],
                                                            [
                                                                progn,
                                                                ['if', ['!=', ring, 0], ['call-void', "rt_acr_uring_dispose", ring]],
                                                                ['sys-void', munmap, tc, 131072],
                                                                ['sys-void', munmap, stk, 524288],
                                                                ['call-void', "rt_spin_unlock", lk],
                                                                ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]],
                                                                [ret]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', si, ['+', si, 1]]
                                ],
                                [
                                    impl,
                                    [apple, [progn]],
                                    [
                                        portable,
                                        [
                                            'if',
                                            ['and', ['==', sim_on, 0], ['==', [load, i64, ['i64->ptr', shards], 40], 0]],
                                            [
                                                'let*',
                                                [
                                                    [nw0, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]],
                                                    [ncpu_r, i64, ['if', ['>', nw0, 0], nw0, [call, "rt_w2p_count_online_cpus"]]],
                                                    [def_wr, i64, ['if', ['<=', ncpu_r, 0], 1, ['if', ['>', ncpu_r, 4], 4, ncpu_r]]],
                                                    [
                                                        nw_sh,
                                                        i64,
                                                        [
                                                            'if',
                                                            ['>', nw0, 0],
                                                            nw0,
                                                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_r_env_workers"]], 18, def_wr, 1, 64]
                                                        ]
                                                    ],
                                                    [wbytes, i64, ['and', ['+', [shl, nw_sh, 7], 4095], -4096]],
                                                    [wshs, i64, [sys, mmap, 0, wbytes, 3, 34, -1, 0]]
                                                ],
                                                [
                                                    'if',
                                                    ['and', ['>', wshs, 0], ['u<=', wshs, -4096]],
                                                    [
                                                        'let',
                                                        [[wi, i64, 0], [ok_w, i64, 1]],
                                                        [
                                                            while,
                                                            ['<', wi, nw_sh],
                                                            [
                                                                'let*',
                                                                [
                                                                    [wsh, i64, ['+', wshs, [shl, wi, 7]]],
                                                                    [wep, i64, [call, "rt_acr_sys_epoll_create1", 524288]],
                                                                    [wev, i64, ['if', ['>=', wep, 0], [call, "rt_acr_sys_eventfd2", 0, 526336], -1]]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['or', ['<', wep, 0], ['<', wev, 0]],
                                                                    [progn, ['if', ['>=', wep, 0], ['sys-void', close, wep]], ['set!', ok_w, 0], [break]]
                                                                ],
                                                                ['call-void', "rt_acr_reactor_pack_ev", ev_i, 1, 0],
                                                                [
                                                                    'if',
                                                                    ['<', [call, "rt_acr_sys_epoll_ctl", wep, 1, wev, ev_i], 0],
                                                                    [progn, ['sys-void', close, wev], ['sys-void', close, wep], ['set!', ok_w, 0], [break]]
                                                                ],
                                                                [store, i64, ['i64->ptr', wsh], 8, wep],
                                                                [store, i64, ['i64->ptr', wsh], 16, wev],
                                                                [store, i64, ['i64->ptr', wsh], 64, ['+', wi, 1]]
                                                            ],
                                                            ['set!', wi, ['+', wi, 1]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['!=', ok_w, 0],
                                                            [
                                                                progn,
                                                                [
                                                                    'if',
                                                                    ['!=', inline_ring, 0],
                                                                    [
                                                                        'let',
                                                                        [[ri, i64, 0]],
                                                                        [
                                                                            while,
                                                                            ['<', ri, nw_sh],
                                                                            [
                                                                                'let',
                                                                                [[ring, i64, [call, "rt_acr_uring_open", 1, ['-', inline_ring, 1]]]],
                                                                                [store, i64, ['i64->ptr', ['+', wshs, [shl, ri, 7]]], 48, ring]
                                                                            ],
                                                                            ['set!', ri, ['+', ri, 1]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0, nw_sh],
                                                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0, wshs]
                                                            ],
                                                            [
                                                                'let',
                                                                [[ci, i64, 0]],
                                                                [
                                                                    while,
                                                                    ['<', ci, wi],
                                                                    [
                                                                        'let',
                                                                        [[wsh, i64, ['+', wshs, [shl, ci, 7]]]],
                                                                        ['sys-void', close, [load, i64, ['i64->ptr', wsh], 16]],
                                                                        ['sys-void', close, [load, i64, ['i64->ptr', wsh], 8]]
                                                                    ],
                                                                    ['set!', ci, ['+', ci, 1]]
                                                                ],
                                                                ['sys-void', munmap, wshs, wbytes]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nshards"]], 0, nshards],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_shard_base"]], 0, shards],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0, 1],
                                ['call-void', "rt_spin_unlock", lk]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_test_stat",
            [[which, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', which, 5], [tailcall, "rt_acr_uring_probe_multi"]],
            [
                'if',
                ['==', which, 8],
                [ret, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_eexist"]], 0]]
            ],
            [
                'if',
                [
                    'or',
                    ['u>', which, 13],
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0]
                ],
                [ret, 0]
            ],
            [
                'let',
                [
                    [ws, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]],
                    [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]],
                    [i, i64, 0],
                    [n, i64, 0]
                ],
                [
                    while,
                    ['and', ['!=', ws, 0], ['<', i, nw]],
                    [
                        'let',
                        [[sb, i64, ['+', ws, [shl, i, 7]]]],
                        ['call-void', "rt_spin_lock", sb],
                        [
                            'let',
                            [[r, i64, [load, i64, ['i64->ptr', sb], 48]]],
                            [
                                'if',
                                ['!=', r, 0],
                                [
                                    'if',
                                    ['or', ['==', which, 7], ['==', which, 11]],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', ['and', [load, i64, ['i64->ptr', r], 240], 8192], 0],
                                            ['or', ['==', which, 7], ['!=', [load, i64, ['i64->ptr', r], 232], 0]]
                                        ],
                                        ['set!', n, ['+', n, 1]]
                                    ],
                                    [
                                        'if',
                                        ['>=', which, 9],
                                        [
                                            'set!',
                                            n,
                                            [
                                                '+',
                                                n,
                                                [
                                                    load,
                                                    i64,
                                                    ['i64->ptr', r],
                                                    [
                                                        'if',
                                                        ['==', which, 12],
                                                        264,
                                                        ['if', ['==', which, 13], 312, ['+', 248, [shl, ['-', which, 9], 3]]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['>=', which, 4],
                                            [
                                                'let',
                                                [[sp, i64, [load, i64, ['i64->ptr', r], 184]]],
                                                [
                                                    while,
                                                    ['!=', sp, 0],
                                                    [
                                                        'if',
                                                        ['or', ['==', which, 4], ['!=', [load, i64, ['i64->ptr', sp], 56], 0]],
                                                        ['set!', n, ['+', n, 1]]
                                                    ],
                                                    ['set!', sp, [load, i64, ['i64->ptr', sp], 40]]
                                                ]
                                            ],
                                            [
                                                'set!',
                                                n,
                                                ['+', n, ['if', ['==', which, 0], 1, [load, i64, ['i64->ptr', r], ['+', 184, [shl, which, 3]]]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['call-void', "rt_spin_unlock", sb]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_acr_uring_shards",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret, 0]],
            [
                'let',
                [
                    [base, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_shard_base"]], 0]],
                    [ns, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nshards"]], 0]],
                    [i, i64, 0],
                    [n, i64, 0]
                ],
                [
                    while,
                    ['<', i, ns],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['+', base, [shl, i, 7]]], 40], 0],
                        ['set!', n, ['+', n, 1]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    'let',
                    [
                        [ws, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]],
                        [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]
                    ],
                    ['set!', i, 0],
                    [
                        while,
                        ['and', ['!=', ws, 0], ['<', i, nw]],
                        [
                            'if',
                            ['!=', ['load-acq', i64, ['i64->ptr', ['+', ws, [shl, i, 7]]], 48], 0],
                            ['set!', n, ['+', n, 1]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wait_fd_key",
            [[fd, i64], [events_mask, i64], [timeout_ms, i64], [close_key, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', fd, 0], [ret, -9]],
            [
                'if',
                ['==', timeout_ms, 0],
                [
                    'let',
                    [[pfd, ptr, [alloca, 8]], [ts, ptr, [alloca, 16]]],
                    [store, i32, pfd, 0, [trunc, i32, fd]],
                    [store, i16, pfd, 4, [trunc, i16, events_mask]],
                    [store, i16, pfd, 6, [trunc, i16, 0]],
                    [store, i64, ts, 0, 0],
                    [store, i64, ts, 8, 0],
                    [
                        'let',
                        [[prc, i64, [sys, ppoll, ['ptr->i64', pfd], 1, ['ptr->i64', ts], 0, 8]]],
                        ['if', ['>', prc, 0], [ret, ['and', [zext, i64, [load, i16, pfd, 6]], 65535]], [ret, prc]]
                    ]
                ]
            ],
            [
                'let',
                [[dl, i64, 0]],
                [
                    'if',
                    ['>', timeout_ms, 0],
                    [
                        'let',
                        [[now, i64, [call, "rt_w1s_now_ns"]]],
                        ['if', ['<', now, 0], [ret, now]],
                        [
                            'let',
                            [[tc, i64, ['if', ['>', timeout_ms, 86400000], 86400000, timeout_ms]]],
                            ['set!', dl, ['+', now, ['*', tc, 1000000]]]
                        ]
                    ]
                ],
                [tailcall, "rt_acr_reactor_wait_impl", fd, events_mask, dl, close_key, 0, 0]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wait_fd_dl",
            [[fd, i64], [events_mask, i64], [dl_ns, i64], [close_key, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', fd, 0], [ret, -9]],
            [
                tailcall,
                "rt_acr_reactor_wait_impl",
                fd,
                events_mask,
                ['if', ['<', dl_ns, 0], 0, dl_ns],
                close_key,
                0,
                1
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wait_fd_tok",
            [[fd, i64], [events_mask, i64], [dl_ns, i64], [close_key, i64], [dtok, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', fd, 0], [ret, -9]],
            [
                tailcall,
                "rt_acr_reactor_wait_impl",
                fd,
                events_mask,
                ['if', ['<', dl_ns, 0], 0, dl_ns],
                close_key,
                0,
                ['or', 1, [shl, dtok, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wait_fd_rel",
            [[fd, i64], [events_mask, i64], [rel_p, i64], [close_key, i64], [dtok, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', fd, 0], [ret, -9]],
            [
                tailcall,
                "rt_acr_reactor_wait_impl",
                fd,
                events_mask,
                ['-', 0, rel_p],
                close_key,
                0,
                ['or', 1, [shl, dtok, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wait_op",
            [[fd, i64], [events_mask, i64], [deadline, i64], [tmo_ms, i64], [close_key, i64], [key2, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            ['if', ['<', fd, 0], [ret, -9, deadline]],
            [
                'if',
                ['<', tmo_ms, 0],
                [
                    'let',
                    [[r0, i64, [call, "rt_acr_reactor_wait_impl", fd, events_mask, 0, close_key, key2, 1]]],
                    [ret, r0, deadline]
                ]
            ],
            [
                'let-mv',
                [[d2, i64], [w2, i64]],
                [call, "rt_acr_net_wait_dl", deadline, tmo_ms],
                ['if', ['<', w2, 0], [ret, 0, deadline]],
                [
                    'let',
                    [[r2, i64, [call, "rt_acr_reactor_wait_impl", fd, events_mask, w2, close_key, key2, 1]]],
                    [ret, r2, d2]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_epoll_link_locked",
            [[sb, i64], [w, i64], [persist, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [epfd, i64, [load, i64, ['i64->ptr', sb], 8]],
                    [whd, i64, ['+', sb, 24]],
                    [fd, i64, [load, i64, ['i64->ptr', w], 16]],
                    [events, i64, [load, i64, ['i64->ptr', w], 24]],
                    [ev, i64, ['ptr->i64', [alloca, 16]]]
                ],
                [
                    'if',
                    ['or', ['!=', persist, 0], ['!=', [call, "rt_acr_reactor_fd_et_locked", fd], 0]],
                    [
                        'let*',
                        [
                            [sp, i64, [call, "rt_acr_reactor_fdst_ptr", fd]],
                            [st, i64, ['if', ['==', sp, 0], 0, [zext, i64, [load, i32, ['i64->ptr', sp], 0]]]]
                        ],
                        ['if', ['==', sp, 0], [ret, -9]],
                        [
                            'if',
                            ['==', ['and', st, 128], 0],
                            [
                                'let*',
                                [[g1, i64, ['and', ['+', [shr, st, 8], 1], 16777215]], [gen, i64, ['if', ['==', g1, 0], 1, g1]]],
                                ['call-void', "rt_acr_reactor_pack_ev", ev, 2147491847, ['or', [shl, gen, 32], ['+', fd, 1]]],
                                [
                                    'let',
                                    [[rc, i64, [call, "rt_acr_sys_epoll_ctl", epfd, 1, fd, ev]]],
                                    ['if', ['==', rc, -17], ['set!', rc, [call, "rt_acr_sys_epoll_ctl", epfd, 3, fd, ev]]],
                                    ['if', ['<', rc, 0], [ret, rc]]
                                ],
                                [
                                    'store-rel',
                                    i32,
                                    ['i64->ptr', sp],
                                    4,
                                    [trunc, i32, ['and', ['+', [zext, i64, [load, i32, ['i64->ptr', sp], 4]], 1], 2147483647]]
                                ],
                                ['set!', st, ['or', [shl, gen, 8], ['or', 128, ['and', st, 32]]]],
                                [store, i32, ['i64->ptr', sp], 0, [trunc, i32, st]]
                            ]
                        ],
                        [
                            'let*',
                            [[mask, i64, ['or', ['and', events, 5], 24]], [ready, i64, ['and', st, mask]]],
                            [
                                'if',
                                ['!=', ready, 0],
                                [
                                    progn,
                                    [store, i32, ['i64->ptr', sp], 0, [trunc, i32, ['and', st, ['xor', mask, -1]]]],
                                    [ret, ready]
                                ]
                            ]
                        ],
                        ['call-void', "rt_acr_reactor_link_locked", whd, w]
                    ],
                    [
                        'let',
                        [[comb, i64, events], [gen, i64, 0]],
                        [
                            'let-mv',
                            [[s0, i64], [noff, i64]],
                            [call, "rt_acr_reactor_fd_iter", whd, fd],
                            [
                                'let',
                                [[scan, i64, s0]],
                                [
                                    while,
                                    ['!=', scan, 0],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['==', [load, i64, ['i64->ptr', scan], 16], fd],
                                            ['==', [load, i64, ['i64->ptr', scan], 112], 0]
                                        ],
                                        [
                                            progn,
                                            ['set!', comb, ['or', comb, [load, i64, ['i64->ptr', scan], 24]]],
                                            ['set!', gen, [load, i64, ['i64->ptr', scan], 136]]
                                        ]
                                    ],
                                    ['set!', scan, [load, i64, ['i64->ptr', ['+', scan, noff]], 0]]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['==', gen, 0],
                            [
                                progn,
                                ['set!', gen, ['or', ['and', ['+', [load, i64, ['i64->ptr', sb], 120], 1], 1073741823], 1073741824]],
                                [store, i64, ['i64->ptr', sb], 120, gen]
                            ]
                        ],
                        [store, i64, ['i64->ptr', w], 136, gen],
                        [
                            'call-void',
                            "rt_acr_reactor_pack_ev",
                            ev,
                            ['or', comb, 1073741824],
                            ['or', [shl, gen, 32], ['+', fd, 1]]
                        ],
                        [
                            'let',
                            [[rc, i64, [call, "rt_acr_sys_epoll_ctl", epfd, 1, fd, ev]]],
                            ['if', ['==', rc, -17], ['set!', rc, [call, "rt_acr_sys_epoll_ctl", epfd, 3, fd, ev]]],
                            ['if', ['<', rc, 0], [ret, rc]]
                        ],
                        ['call-void', "rt_acr_reactor_link_locked", whd, w]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wait_impl",
            [[fd, i64], [events_mask, i64], [dl0, i64], [close_key, i64], [key2, i64], [persist, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['==', key2, 0],
                [tailcall, "rt_acr_reactor_wait_park", fd, events_mask, dl0, close_key, 0, persist]
            ],
            [xadd, i64, ['i64->ptr', ['sym-addr', "acr_reactor_k2n"]], 0, 1],
            [fence],
            [
                'let',
                [[r, i64, [call, "rt_acr_reactor_wait_park", fd, events_mask, dl0, close_key, key2, persist]]],
                [xadd, i64, ['i64->ptr', ['sym-addr', "acr_reactor_k2n"]], 0, -1],
                [ret, r]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_publish_wait",
            [[sb, i64], [owner, i64], [dl, i64], [on_ring, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[earlier, i64, 0], [kick, i64, 0], [target, i64, 0], [mode, i64, 0], [wake_peer, i64, 0]],
                [
                    'let*',
                    [
                        [
                            cw,
                            i64,
                            ['if', ['==', owner, 0], 0, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]]
                        ],
                        [
                            local,
                            i64,
                            ['if', ['and', ['!=', cw, 0], ['==', ['+', [load, i64, ['i64->ptr', cw], 72], 1], owner]], 1, 0]
                        ]
                    ],
                    [
                        'if',
                        ['!=', dl, 0],
                        [
                            'let*',
                            [
                                [hint, ptr, ['i64->ptr', ['+', sb, ['if', ['==', owner, 0], 32, 40]]]],
                                [old, i64, [load, i64, hint, 0]]
                            ],
                            [
                                'if',
                                ['or', ['==', old, 0], ['<', dl, old]],
                                [
                                    progn,
                                    ['set!', earlier, 1],
                                    [
                                        'if',
                                        ['or', ['==', owner, 0], ['!=', local, 0]],
                                        ['store-rel', i64, hint, 0, dl],
                                        [xchg, i64, hint, 0, dl]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', owner, 0],
                        ['set!', kick, ['if', ['==', on_ring, 0], earlier, 0]],
                        [
                            'if',
                            ['==', local, 0],
                            [
                                'let',
                                [[warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]]],
                                [
                                    'if',
                                    ['!=', warr, 0],
                                    [
                                        progn,
                                        ['set!', target, ['+', warr, ['*', ['-', owner, 1], 192]]],
                                        ['store-rel', i64, ['i64->ptr', sb], 80, 1],
                                        ['set!', wake_peer, 1],
                                        [
                                            'let',
                                            [[sleep_mode, i64, ['load-acq', i64, ['i64->ptr', target], 176]]],
                                            [
                                                'if',
                                                ['==', sleep_mode, 1],
                                                ['set!', mode, [call, "rt_acr_claim_worker_wake_ex", target]],
                                                ['if', ['==', sleep_mode, 2], ['set!', kick, ['or', earlier, ['if', ['==', on_ring, 3], 1, 0]]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", sb],
                ['if', ['!=', mode, 0], ['call-void', "rt_acr_signal_worker", target, mode]],
                [
                    'if',
                    ['!=', wake_peer, 0],
                    [
                        progn,
                        [fence],
                        [
                            'if',
                            [
                                'or',
                                ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_steal_enabled"]], 0], 0],
                                ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_idle_sleepers"]], 0], 0]
                            ],
                            ['call-void', "rt_acr_signal_sleeping_peer", target]
                        ]
                    ]
                ],
                [
                    impl,
                    [
                        apple,
                        ['if', ['!=', kick, 0], ['call-void', "rt_acr_kqueue_wake", [load, i64, ['i64->ptr', sb], 8]]]
                    ],
                    [portable, ['if', ['!=', kick, 0], ['call-void', "rt_acr_uring_kick", sb]]]
                ]
            ]
        ]
    ].

%% Return the reactor park and wait-fd routines (kept right after xa-acr-reactor-core-routines in the forms order).
% local
xa_acr_reactor_wait_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_wait_park",
            [[fd, i64], [events_mask, i64], [dl0, i64], [close_key, i64], [key2, i64], [persist0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['call-void', "rt_acr_reactor_ensure"],
            [
                'let*',
                [
                    [persist, i64, ['and', persist0, 1]],
                    [dtok, i64, [shr, persist0, 1]],
                    [rel_p, i64, ['if', ['<', dl0, 0], ['-', 0, dl0], 0]],
                    [tns, i64, ['if', ['!=', rel_p, 0], [load, i64, ['i64->ptr', rel_p], 0], 0]],
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [dl, i64, ['if', ['<=', dl0, 0], 0, dl0]],
                    [sb, i64, [call, "rt_acr_reactor_lock_route", fd, persist]],
                    [owner, i64, [load, i64, ['i64->ptr', sb], 64]],
                    [whd, i64, ['+', sb, 24]],
                    [w, i64, ['ptr->i64', [alloca, 152]]]
                ],
                ['if', ['!=', rel_p, 0], [store, i64, ['i64->ptr', rel_p], 0, 0]],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2],
                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -4]]
                ],
                [
                    'if',
                    ['!=', close_key, 0],
                    [
                        'let',
                        [[ux_bit, i64, [shl, 1, 62]]],
                        [
                            'if',
                            ['==', ['and', close_key, ux_bit], 0],
                            [
                                'if',
                                [
                                    'or',
                                    ['<', close_key, 4097],
                                    ['u>', close_key, 1152921504606846976],
                                    ['==', [call, "rt_acr_tcp_fd_live_p", ['-', close_key, 1]], 0]
                                ],
                                [progn, ['call-void', "rt_spin_unlock", sb], [ret, -9]]
                            ],
                            [
                                'let',
                                [[uh, i64, ['-', ['and', close_key, ['-', ux_bit, 1]], 1]]],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['<', uh, 4096],
                                        [
                                            '!=',
                                            [
                                                'load-acq',
                                                i64,
                                                ['i64->ptr', ['+', ['sym-addr', "rt_unix_fd_tab"], [shl, ['and', uh, 4095], 3]]],
                                                0
                                            ],
                                            uh
                                        ]
                                    ],
                                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -9]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    [
                        'and',
                        ['!=', key2, 0],
                        [
                            'or',
                            ['<', key2, 4097],
                            ['u>', key2, 1152921504606846976],
                            ['==', [call, "rt_acr_tcp_fd_live_p", ['-', key2, 1]], 0]
                        ]
                    ],
                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -9]]
                ],
                [
                    'if',
                    ['!=', dtok, 0],
                    [
                        'let',
                        [[epp, i64, [call, "rt_acr_reactor_fdep_ptr", fd]]],
                        [
                            'if',
                            ['or', ['==', epp, 0], ['!=', [zext, i64, [load, i32, ['i64->ptr', epp], 0]], ['-', dtok, 1]]],
                            [progn, ['call-void', "rt_spin_unlock", sb], [ret, 1]]
                        ]
                    ]
                ],
                [store, i64, ['i64->ptr', w], 144, 0],
                [
                    'if',
                    ['!=', rel_p, 0],
                    [
                        'let',
                        [[cw, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]]],
                        [
                            'if',
                            ['and', ['!=', owner, 0], ['!=', cw, 0], ['==', ['+', [load, i64, ['i64->ptr', cw], 72], 1], owner]],
                            [progn, ['set!', dl, 1], [store, i64, ['i64->ptr', w], 144, tns]],
                            [
                                'let',
                                [[now, i64, [call, "rt_w1s_now_ns"]]],
                                ['if', ['<', now, 0], [progn, ['call-void', "rt_spin_unlock", sb], [ret, 0]]],
                                ['set!', dl, ['+', now, tns]]
                            ]
                        ]
                    ]
                ],
                [store, i64, ['i64->ptr', w], 16, fd],
                [store, i64, ['i64->ptr', w], 24, events_mask],
                [store, i64, ['i64->ptr', w], 32, dl],
                [store, i64, ['i64->ptr', w], 40, act],
                [store, i64, ['i64->ptr', w], 48, 0],
                [store, i64, ['i64->ptr', w], 56, 0],
                [store, i64, ['i64->ptr', w], 64, close_key],
                [store, i64, ['i64->ptr', w], 72, 0],
                [store, i64, ['i64->ptr', w], 80, key2],
                [store, i64, ['i64->ptr', w], 88, 0],
                [store, i64, ['i64->ptr', w], 104, 0],
                ['store-rel', i64, ['i64->ptr', act], 216, 0],
                [
                    'if',
                    ['and', ['!=', dl, 0], ['<', [call, "rt_acr_reactor_heap_push", sb, w], 0]],
                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -12]]
                ],
                [
                    'let*',
                    [
                        [
                            ring,
                            i64,
                            ['if', ['and', ['!=', owner, 0], ['!=', persist, 0]], [load, i64, ['i64->ptr', sb], 48], 0]
                        ],
                        [sp, i64, ['if', ['!=', ring, 0], [call, "rt_acr_reactor_fdst_ptr", fd], 0]],
                        [
                            on_ring,
                            i64,
                            [
                                'if',
                                ['and', ['==', owner, 0], ['!=', persist, 0], ['!=', [load, i64, ['i64->ptr', sb], 40], 0]],
                                1,
                                0
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['!=', sp, 0],
                        [
                            'let*',
                            [
                                [st, i64, [zext, i64, [load, i32, ['i64->ptr', sp], 0]]],
                                [mask, i64, ['or', ['and', events_mask, 5], 24]],
                                [ready, i64, ['and', st, mask]]
                            ],
                            [
                                'if',
                                ['==', ['and', st, 128], 0],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['!=', ready, 0],
                                        [
                                            progn,
                                            [store, i32, ['i64->ptr', sp], 0, [trunc, i32, ['and', st, ['xor', mask, -1]]]],
                                            ['call-void', "rt_acr_reactor_heap_remove", sb, w],
                                            ['call-void', "rt_spin_unlock", sb],
                                            [ret, ready]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[out, i64, ['and', events_mask, 4]]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['!=', [load, i64, ['i64->ptr', sp], 24], 0],
                                                ['or', ['==', out, 0], ['!=', [load, i64, ['i64->ptr', sp], 56], 0]]
                                            ],
                                            ['set!', on_ring, 2],
                                            [progn, [call, "rt_acr_uring_watch_locked", ring, sp, fd, out], ['set!', on_ring, 3]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [store, i64, ['i64->ptr', w], 112, ['if', ['==', on_ring, 3], 2, on_ring]],
                    [
                        'if',
                        ['!=', on_ring, 0],
                        [
                            progn,
                            ['call-void', "rt_acr_reactor_link_locked", whd, w],
                            ['if', ['==', on_ring, 1], ['call-void', "rt_acr_uring_queue_locked", sb, w]]
                        ],
                        [
                            'let',
                            [[rc, i64, [call, "rt_acr_reactor_epoll_link_locked", sb, w, persist]]],
                            [
                                'if',
                                ['!=', rc, 0],
                                [
                                    progn,
                                    ['call-void', "rt_acr_reactor_heap_remove", sb, w],
                                    ['call-void', "rt_spin_unlock", sb],
                                    [ret, rc]
                                ]
                            ]
                        ]
                    ],
                    ['call-void', "rt_acr_reactor_publish_wait", sb, owner, dl, on_ring]
                ],
                ['call-void', "rt_acr_park_wait_io", act],
                [
                    while,
                    ['==', ['load-acq', i64, ['i64->ptr', w], 56], 0],
                    ['call-void', "rt_acr_park_wait_io", act]
                ],
                [
                    'if',
                    ['!=', rel_p, 0],
                    [
                        store,
                        i64,
                        ['i64->ptr', rel_p],
                        0,
                        ['if', ['==', [load, i64, ['i64->ptr', w], 144], 0], [load, i64, ['i64->ptr', w], 32], 0]
                    ]
                ],
                [ret, [load, i64, ['i64->ptr', w], 48]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wait_fd",
            [[fd, i64], [events_mask, i64], [timeout_ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_acr_reactor_wait_fd_key", fd, events_mask, timeout_ms, 0]
        ],
        [
            routine,
            "rt_acr_epoll_wait_fd",
            [[fd, i64], [events, i64], [timeout_ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_acr_reactor_wait_fd", fd, events, timeout_ms]
        ]
    ].

%% Return Alien-S v2 routines for all 8 non-blocking green-actor unix-* builtins.
% local
xa_acr_reactor_unix_routines() ->
    [
        [
            routine,
            "rt_acr_ux_lstat",
            [[cpath, i64], [out_i, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    android,
                    [
                        'let',
                        [[buf, ptr, [alloca, 256]]],
                        [memset, buf, 0, 256],
                        [
                            'let',
                            [[rc, i64, [sys, newfstatat, -100, cpath, ['ptr->i64', buf], 256]]],
                            ['if', ['!=', rc, 0], [ret, rc]],
                            [
                                'let*',
                                [
                                    [st_dev, i64, [load, i64, buf, 0]],
                                    [maj, i64, ['or', ['and', [shr, st_dev, 8], 4095], ['and', [shr, st_dev, 32], 4294963200]]],
                                    [min, i64, ['or', ['and', st_dev, 255], ['and', [shr, st_dev, 12], 4294967040]]],
                                    [
                                        mode,
                                        i64,
                                        [
                                            'if',
                                            ['==', ['arch-id'], 0],
                                            ['and', [zext, i64, [load, i32, buf, 24]], 4294967295],
                                            ['and', [zext, i64, [load, i32, buf, 16]], 4294967295]
                                        ]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', out_i], 0, mode],
                                [store, i64, ['i64->ptr', out_i], 24, [load, i64, buf, 8]],
                                [store, i64, ['i64->ptr', out_i], 32, ['or', [shl, maj, 32], min]],
                                [ret, 0]
                            ]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[buf, ptr, [alloca, 256]]],
                        [memset, buf, 0, 256],
                        [
                            'let',
                            [[rc, i64, [sys, statx, -100, cpath, 2304, 2047, ['ptr->i64', buf]]]],
                            [
                                'if',
                                ['==', rc, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', out_i], 0, ['and', [zext, i64, [load, i16, buf, 28]], 65535]],
                                    [store, i64, ['i64->ptr', out_i], 24, [load, i64, buf, 32]],
                                    [
                                        store,
                                        i64,
                                        ['i64->ptr', out_i],
                                        32,
                                        [
                                            'or',
                                            [shl, [zext, i64, [load, i32, buf, 136]], 32],
                                            ['and', [zext, i64, [load, i32, buf, 140]], 4294967295]
                                        ]
                                    ],
                                    [ret, 0]
                                ]
                            ],
                            [
                                'if',
                                ['or', ['==', rc, -38], ['==', rc, -1]],
                                [
                                    progn,
                                    [memset, buf, 0, 256],
                                    ['set!', rc, [sys, newfstatat, -100, cpath, ['ptr->i64', buf], 256]],
                                    [
                                        'if',
                                        ['==', rc, 0],
                                        [
                                            'let*',
                                            [
                                                [st_dev, i64, [load, i64, buf, 0]],
                                                [maj, i64, ['or', ['and', [shr, st_dev, 8], 4095], ['and', [shr, st_dev, 32], 4294963200]]],
                                                [min, i64, ['or', ['and', st_dev, 255], ['and', [shr, st_dev, 12], 4294967040]]],
                                                [
                                                    mode,
                                                    i64,
                                                    [
                                                        'if',
                                                        ['==', ['arch-id'], 0],
                                                        ['and', [zext, i64, [load, i32, buf, 24]], 4294967295],
                                                        ['and', [zext, i64, [load, i32, buf, 16]], 4294967295]
                                                    ]
                                                ]
                                            ],
                                            [store, i64, ['i64->ptr', out_i], 0, mode],
                                            [store, i64, ['i64->ptr', out_i], 24, [load, i64, buf, 8]],
                                            [store, i64, ['i64->ptr', out_i], 32, ['or', [shl, maj, 32], min]],
                                            [ret, 0]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, rc]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_unix_listen",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[w, i64, ['val->i64', path]]],
                ['if', ['!=', ['and', w, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', w, 2]], 8]]],
                    ['if', ['or', ['<', slen, 1], ['>', slen, 107]], [ret, [nil]]],
                    ['call-void', "rt_w1s_str_check_no_nul", path],
                    [
                        'let',
                        [[sfd, i64, [sys, socket, 1, 526337, 0]]],
                        ['if', ['<', sfd, 0], [ret, [nil]]],
                        ['if', ['u>=', sfd, 4096], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                        [
                            'let',
                            [[sa, i64, ['ptr->i64', [alloca, 112]]], [st_i, i64, ['ptr->i64', [alloca, 48]]]],
                            ['call-void', "rt_w1s_fill_sockaddr", sa, path],
                            [
                                'let',
                                [[path_cstr, i64, ['+', sa, 2]]],
                                ['if', ['<', [sys, bind, sfd, sa, 110], 0], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                                [
                                    'if',
                                    ['<', [call, "rt_acr_ux_lstat", path_cstr, st_i], 0],
                                    [progn, ['sys-void', close, sfd], [ret, [nil]]]
                                ],
                                [
                                    'let*',
                                    [
                                        [mode, i64, [load, i64, ['i64->ptr', st_i], 0]],
                                        [ino, i64, [load, i64, ['i64->ptr', st_i], 24]],
                                        [dev, i64, [load, i64, ['i64->ptr', st_i], 32]]
                                    ],
                                    ['if', ['!=', ['and', mode, 61440], 49152], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                                    [
                                        'if',
                                        ['or', ['<', [sys, fchmodat, -100, path_cstr, 384, 0], 0], ['<', [sys, listen, sfd, 128], 0]],
                                        [
                                            progn,
                                            [
                                                'if',
                                                ['==', [call, "rt_acr_ux_lstat", path_cstr, st_i], 0],
                                                [
                                                    'let',
                                                    [
                                                        [cur_mode, i64, [load, i64, ['i64->ptr', st_i], 0]],
                                                        [cur_ino, i64, [load, i64, ['i64->ptr', st_i], 24]],
                                                        [cur_dev, i64, [load, i64, ['i64->ptr', st_i], 32]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['==', ['and', cur_mode, 61440], 49152], ['==', cur_ino, ino], ['==', cur_dev, dev]],
                                                        ['sys-void', unlinkat, -100, path_cstr, 0]
                                                    ]
                                                ]
                                            ],
                                            ['sys-void', close, sfd],
                                            [ret, [nil]]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[pub, val, [call, "rt_w1s_ux_fd_publish", sfd]]],
                                        [
                                            'if',
                                            ['==', ['val->i64', pub], 7],
                                            [
                                                'if',
                                                ['==', [call, "rt_acr_ux_lstat", path_cstr, st_i], 0],
                                                [
                                                    'let',
                                                    [
                                                        [cur_mode, i64, [load, i64, ['i64->ptr', st_i], 0]],
                                                        [cur_ino, i64, [load, i64, ['i64->ptr', st_i], 24]],
                                                        [cur_dev, i64, [load, i64, ['i64->ptr', st_i], 32]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['==', ['and', cur_mode, 61440], 49152], ['==', cur_ino, ino], ['==', cur_dev, dev]],
                                                        ['sys-void', unlinkat, -100, path_cstr, 0]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [ret, pub]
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
            "rt_acr_unix_connect",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[w, i64, ['val->i64', path]]],
                ['if', ['!=', ['and', w, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', w, 2]], 8]]],
                    ['if', ['or', ['<', slen, 1], ['>', slen, 107]], [ret, [nil]]],
                    ['call-void', "rt_w1s_str_check_no_nul", path],
                    [
                        'let',
                        [[sfd, i64, [sys, socket, 1, 526337, 0]]],
                        ['if', ['<', sfd, 0], [ret, [nil]]],
                        ['if', ['u>=', sfd, 4096], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                        [
                            'let',
                            [[sa, i64, ['ptr->i64', [alloca, 112]]], [retries, i64, 0]],
                            ['call-void', "rt_w1s_fill_sockaddr", sa, path],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let',
                                    [[rc, i64, [sys, connect, sfd, sa, 110]]],
                                    ['if', ['==', rc, 0], [break]],
                                    ['if', ['==', rc, -4], [continue]],
                                    [
                                        'if',
                                        ['==', rc, -115],
                                        [
                                            'let',
                                            [[ev, i64, [call, "rt_acr_reactor_wait_fd", sfd, 4, -1]]],
                                            ['if', ['<=', ev, 0], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                                            [
                                                'let',
                                                [[so_err, ptr, [alloca, 8]], [optlen, ptr, [alloca, 8]]],
                                                [store, i32, so_err, 0, [trunc, i32, 0]],
                                                [store, i32, optlen, 0, [trunc, i32, 4]],
                                                [
                                                    impl,
                                                    [
                                                        apple,
                                                        [
                                                            'if',
                                                            [
                                                                'or',
                                                                ['<', [call, "rt_pal_getsockopt", sfd, 1, 4, ['ptr->i64', so_err], ['ptr->i64', optlen]], 0],
                                                                ['!=', [zext, i64, [load, i32, so_err, 0]], 0]
                                                            ],
                                                            [progn, ['sys-void', close, sfd], [ret, [nil]]]
                                                        ]
                                                    ],
                                                    [
                                                        portable,
                                                        [
                                                            'if',
                                                            [
                                                                'or',
                                                                ['<', [sys, getsockopt, sfd, 1, 4, ['ptr->i64', so_err], ['ptr->i64', optlen]], 0],
                                                                ['!=', [zext, i64, [load, i32, so_err, 0]], 0]
                                                            ],
                                                            [progn, ['sys-void', close, sfd], [ret, [nil]]]
                                                        ]
                                                    ]
                                                ],
                                                [break]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', rc, -11],
                                        [
                                            progn,
                                            ['set!', retries, ['+', retries, 1]],
                                            ['if', ['>', retries, 500], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                                            [call, "rt_acr_reactor_wait_fd", sfd, 4, 10],
                                            [continue]
                                        ]
                                    ],
                                    ['sys-void', close, sfd],
                                    [ret, [nil]]
                                ]
                            ],
                            [tailcall, "rt_w1s_ux_fd_publish", sfd]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_unix_accept",
            [[h, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[hw, i64, ['val->i64', h]]],
                ['if', ['!=', ['and', hw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[lfd, i64, [call, "rt_w1s_ux_fd_get", [sar, hw, 3], 0]]],
                    ['if', ['<', lfd, 0], [ret, [nil]]],
                    [
                        'let',
                        [[cfd, i64, -1]],
                        [
                            while,
                            ['==', 1, 1],
                            ['set!', cfd, [sys, accept4, lfd, 0, 0, 526336]],
                            ['if', ['==', cfd, -4], [continue]],
                            [
                                'if',
                                ['==', cfd, -11],
                                [
                                    'let',
                                    [
                                        [
                                            ev,
                                            i64,
                                            [call, "rt_acr_reactor_wait_fd_key", lfd, 1, -1, ['or', [shl, 1, 62], ['+', [sar, hw, 3], 1]]]
                                        ]
                                    ],
                                    ['if', ['>', ev, 0], [continue]],
                                    ['set!', cfd, -1],
                                    [break]
                                ]
                            ],
                            [break]
                        ],
                        ['call-void', "rt_acr_reactor_del_fd", lfd, 1],
                        ['sys-void', close, lfd],
                        ['if', ['<', cfd, 0], [ret, [nil]]],
                        [tailcall, "rt_w1s_ux_fd_publish", cfd]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_ux_read_line_impl",
            [[h, val], [max_b, i64], [tmo_ms, i64]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[hw, i64, ['val->i64', h]]],
                ['if', ['!=', ['and', hw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[fd, i64, [call, "rt_w1s_ux_fd_get", [sar, hw, 3], 0]]],
                    ['if', ['<', fd, 0], [ret, [nil]]],
                    [
                        'let',
                        [[tc, i64, ['tc-load', base]], [deadline, i64, -1]],
                        [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, ['+', fd, 1]],
                        [
                            'if',
                            ['>=', tmo_ms, 0],
                            [
                                'let',
                                [[now, i64, [call, "rt_w1s_now_ns"]]],
                                [
                                    'if',
                                    ['<', now, 0],
                                    [progn, [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0], ['sys-void', close, fd], [ret, [nil]]]
                                ],
                                [
                                    'let-mv',
                                    [[dl, i64], [ovf, b1]],
                                    ['add-ovf', now, ['*', tmo_ms, 1000000]],
                                    [
                                        'if',
                                        ovf,
                                        [progn, [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0], ['sys-void', close, fd], [ret, [nil]]]
                                    ],
                                    ['set!', deadline, dl]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [cap, i64, ['if', ['>=', tmo_ms, 0], ['+', max_b, 1], max_b]],
                                [buf, i64, [call, "rt_w1s_mmap_anon", cap, 1]]
                            ],
                            [
                                'if',
                                ['<=', buf, 0],
                                [progn, [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0], ['sys-void', close, fd], [ret, [nil]]]
                            ],
                            [store, i64, ['i64->ptr', ['+', tc, 88]], 0, buf],
                            [store, i64, ['i64->ptr', ['+', tc, 312]], 0, cap],
                            [
                                'let',
                                [[n, i64, 0], [got, i64, 0], [failed, i64, 0], [peek_buf, i64, ['ptr->i64', [alloca, 4096]]]],
                                [
                                    while,
                                    ['==', 1, 1],
                                    [
                                        'if',
                                        ['>=', deadline, 0],
                                        [
                                            'let',
                                            [[left, i64, ['-', deadline, [call, "rt_w1s_now_ns"]]]],
                                            ['if', ['<=', left, 0], [progn, ['set!', failed, 1], [break]]]
                                        ]
                                    ],
                                    ['if', ['u>=', n, cap], [progn, ['set!', failed, 1], [break]]],
                                    [
                                        'let*',
                                        [
                                            [rem_cap, i64, ['-', cap, n]],
                                            [want, i64, ['if', ['>', rem_cap, 4096], 4096, rem_cap]],
                                            [rc, i64, [sys, recvfrom, fd, peek_buf, want, 66, 0, 0]]
                                        ],
                                        ['if', ['==', rc, -4], [continue]],
                                        [
                                            'if',
                                            ['==', rc, -11],
                                            [
                                                'let',
                                                [[wms, i64, -1]],
                                                [
                                                    'if',
                                                    ['>=', deadline, 0],
                                                    [
                                                        'let',
                                                        [[left, i64, ['-', deadline, [call, "rt_w1s_now_ns"]]]],
                                                        ['if', ['<=', left, 0], [progn, ['set!', failed, 1], [break]]],
                                                        ['set!', wms, [sdiv, ['+', left, 999999], 1000000]],
                                                        ['if', ['<', wms, 1], ['set!', wms, 1]]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [
                                                        [
                                                            ev,
                                                            i64,
                                                            [call, "rt_acr_reactor_wait_fd_key", fd, 1, wms, ['or', [shl, 1, 62], ['+', [sar, hw, 3], 1]]]
                                                        ]
                                                    ],
                                                    ['if', ['>', ev, 0], [continue]],
                                                    ['set!', failed, 1],
                                                    [break]
                                                ]
                                            ]
                                        ],
                                        ['if', ['<', rc, 0], [progn, ['set!', failed, 1], [break]]],
                                        ['if', ['==', rc, 0], [progn, ['if', ['>=', deadline, 0], ['set!', failed, 1]], [break]]],
                                        [
                                            'let',
                                            [[j, i64, 0], [found_nl, i64, 0]],
                                            [
                                                while,
                                                ['<', j, rc],
                                                [
                                                    'if',
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', peek_buf], j]], 10],
                                                    [progn, ['set!', found_nl, 1], [break]]
                                                ],
                                                ['set!', j, ['+', j, 1]]
                                            ],
                                            [
                                                'let',
                                                [[consume, i64, ['if', ['!=', found_nl, 0], ['+', j, 1], rc]], [off, i64, 0], [c_err, i64, 0]],
                                                [
                                                    while,
                                                    ['<', off, consume],
                                                    [
                                                        'let',
                                                        [[crc, i64, [sys, recvfrom, fd, ['+', ['+', buf, n], off], ['-', consume, off], 64, 0, 0]]],
                                                        [
                                                            'if',
                                                            ['==', crc, -4],
                                                            [
                                                                progn,
                                                                [
                                                                    'if',
                                                                    ['and', ['>=', deadline, 0], ['<=', ['-', deadline, [call, "rt_w1s_now_ns"]], 0]],
                                                                    [progn, ['set!', c_err, 1], [break]]
                                                                ],
                                                                [continue]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', crc, -11],
                                                            [
                                                                'let',
                                                                [[wms, i64, -1]],
                                                                [
                                                                    'if',
                                                                    ['>=', deadline, 0],
                                                                    [
                                                                        'let',
                                                                        [[left, i64, ['-', deadline, [call, "rt_w1s_now_ns"]]]],
                                                                        ['if', ['<=', left, 0], [progn, ['set!', c_err, 1], [break]]],
                                                                        ['set!', wms, [sdiv, ['+', left, 999999], 1000000]],
                                                                        ['if', ['<', wms, 1], ['set!', wms, 1]]
                                                                    ]
                                                                ],
                                                                [
                                                                    'let',
                                                                    [
                                                                        [
                                                                            ev,
                                                                            i64,
                                                                            [call, "rt_acr_reactor_wait_fd_key", fd, 1, wms, ['or', [shl, 1, 62], ['+', [sar, hw, 3], 1]]]
                                                                        ]
                                                                    ],
                                                                    ['if', ['>', ev, 0], [continue]],
                                                                    ['set!', c_err, 1],
                                                                    [break]
                                                                ]
                                                            ]
                                                        ],
                                                        ['if', ['<=', crc, 0], [progn, ['set!', c_err, 1], [break]]],
                                                        ['set!', off, ['+', off, crc]]
                                                    ]
                                                ],
                                                ['if', ['!=', c_err, 0], [progn, ['set!', failed, 1], [break]]],
                                                ['set!', got, 1],
                                                ['if', ['!=', found_nl, 0], [progn, ['set!', n, ['+', n, j]], [break]]],
                                                ['set!', n, ['+', n, consume]]
                                            ]
                                        ]
                                    ]
                                ],
                                ['call-void', "rt_acr_reactor_del_fd", fd, 1],
                                [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                ['sys-void', close, fd],
                                [
                                    'if',
                                    ['or', ['!=', failed, 0], ['==', got, 0]],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                        ['sys-void', munmap, buf, cap],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['and', ['>', n, 0], ['==', [zext, i64, [load, i8, ['i64->ptr', buf], ['-', n, 1]]], 13]],
                                    ['set!', n, ['-', n, 1]]
                                ],
                                [
                                    'let',
                                    [[s, val, [call, "rt_w1s_str_from_buf", buf, n]]],
                                    [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                    [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                    ['sys-void', munmap, buf, cap],
                                    [ret, s]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_unix_read_line",
            [[h, val]],
            '->',
            [val],
            [tailcall, "rt_acr_ux_read_line_impl", h, 16777216, -1]
        ],
        [
            routine,
            "rt_acr_unix_read_line_bounded",
            [[h, val], [max_bytes, val], [timeout_ms, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[mw, i64, ['val->i64', max_bytes]], [tw, i64, ['val->i64', timeout_ms]]],
                [
                    'if',
                    ['or', ['!=', ['and', mw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[mb, i64, [sar, mw, 3]], [tm, i64, [sar, tw, 3]]],
                    [
                        'if',
                        ['or', ['<', mb, 1], ['>', mb, 16777216], ['<', tm, 1], ['>', tm, 60000]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [tailcall, "rt_acr_ux_read_line_impl", h, mb, tm]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_ux_write_impl",
            [[h, val], [s, val], [tmo_ms, i64]],
            '->',
            [val],
            [
                'let',
                [[hw, i64, ['val->i64', h]], [sw, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', hw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                ['if', ['!=', ['and', sw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[fd, i64, [call, "rt_w1s_ux_fd_get", [sar, hw, 3], 0]]],
                    ['if', ['<', fd, 0], [ret, [nil]]],
                    [
                        'let',
                        [[deadline, i64, -1]],
                        [
                            'if',
                            ['>=', tmo_ms, 0],
                            [
                                'let',
                                [[now, i64, [call, "rt_w1s_now_ns"]]],
                                ['if', ['<', now, 0], [progn, ['sys-void', close, fd], [ret, [nil]]]],
                                [
                                    'let-mv',
                                    [[dl, i64], [ovf, b1]],
                                    ['add-ovf', now, ['*', tmo_ms, 1000000]],
                                    ['if', ovf, [progn, ['sys-void', close, fd], [ret, [nil]]]],
                                    ['set!', deadline, dl]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [[slen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', s], 2]], 8]], [off, i64, 0], [ok, i64, 1]],
                            [
                                while,
                                ['<', off, slen],
                                [
                                    'if',
                                    ['>=', deadline, 0],
                                    ['if', ['<=', ['-', deadline, [call, "rt_w1s_now_ns"]], 0], [progn, ['set!', ok, 0], [break]]]
                                ],
                                [
                                    'let*',
                                    [
                                        [p, i64, ['+', ['+', ['-', ['val->i64', s], 2], 16], off]],
                                        [rc, i64, [sys, sendto, fd, p, ['-', slen, off], 16448, 0, 0]]
                                    ],
                                    ['if', ['==', rc, -4], [continue]],
                                    [
                                        'if',
                                        ['==', rc, -11],
                                        [
                                            'let',
                                            [[wms, i64, -1]],
                                            [
                                                'if',
                                                ['>=', deadline, 0],
                                                [
                                                    'let',
                                                    [[left, i64, ['-', deadline, [call, "rt_w1s_now_ns"]]]],
                                                    ['if', ['<=', left, 0], [progn, ['set!', ok, 0], [break]]],
                                                    ['set!', wms, [sdiv, ['+', left, 999999], 1000000]],
                                                    ['if', ['<', wms, 1], ['set!', wms, 1]]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [
                                                    [
                                                        ev,
                                                        i64,
                                                        [call, "rt_acr_reactor_wait_fd_key", fd, 4, wms, ['or', [shl, 1, 62], ['+', [sar, hw, 3], 1]]]
                                                    ]
                                                ],
                                                ['if', ['>', ev, 0], [continue]],
                                                ['set!', ok, 0],
                                                [break]
                                            ]
                                        ]
                                    ],
                                    ['if', ['<=', rc, 0], [progn, ['set!', ok, 0], [break]]],
                                    ['set!', off, ['+', off, rc]]
                                ]
                            ],
                            ['call-void', "rt_acr_reactor_del_fd", fd, 1],
                            ['sys-void', close, fd],
                            [ret, ['if', ['!=', ok, 0], [true], [nil]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_unix_write",
            [[h, val], [s, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [tailcall, "rt_acr_ux_write_impl", h, s, -1]
        ],
        [
            routine,
            "rt_acr_unix_write_bounded",
            [[h, val], [s, val], [timeout_ms, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[tw, i64, ['val->i64', timeout_ms]]],
                ['if', ['!=', ['and', tw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[tm, i64, [sar, tw, 3]]],
                    ['if', ['or', ['<', tm, 1], ['>', tm, 60000]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [tailcall, "rt_acr_ux_write_impl", h, s, tm]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_unix_close",
            [[h, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[hw, i64, ['val->i64', h]]],
                ['if', ['!=', ['and', hw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [[uh, i64, [sar, hw, 3]], [fd, i64, [call, "rt_w1s_ux_fd_get", uh, 1]]],
                    ['if', ['<', fd, 0], [ret, [nil]]],
                    ['sys-void', shutdown, fd, 2],
                    ['call-void', "rt_acr_reactor_cancel_key", ['or', [shl, 1, 62], ['+', uh, 1]]],
                    ['call-void', "rt_acr_reactor_del_fd", fd, 1],
                    ['sys-void', close, fd],
                    [ret, [true]]
                ]
            ]
        ]
    ].

%% Return Alien-S v2 routines for the owned TCP handle table and all 6 non-blocking IPv4 TCP primitives.
% local
xa_acr_reactor_tcp_routines() ->
    [
        [
            routine,
            "rt_acr_tcp_fd_lock_ptr",
            [[h, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, ['+', ['sym-addr', "acr_tcp_fd_locks"], [shl, ['and', h, 7], 6]]]
        ],
        [
            routine,
            "rt_acr_tcp_fd_publish",
            [[fd, i64]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_acr_tcp_fd_publish_kind", fd, 0]
        ],
        [
            routine,
            "rt_acr_tcp_fd_publish_stream",
            [[fd, i64]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_acr_tcp_fd_publish_kind", fd, 1]
        ],
        [
            routine,
            "rt_acr_tcp_fd_publish_kind",
            [[fd, i64], [kind, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['or', ['<', fd, 0], ['u>=', fd, 65536]],
                [progn, ['if', ['>=', fd, 0], ['sys-void', close, fd]], [ret, [nil]]]
            ],
            [
                'let',
                [[init_lk, i64, ['sym-addr', "acr_tcp_fd_lock"]], [tp, i64, ['sym-addr', "acr_tcp_fd_tbl"]]],
                ['call-void', "rt_spin_lock", init_lk],
                [
                    'let',
                    [[tbl, i64, [load, i64, ['i64->ptr', tp], 0]]],
                    [
                        'if',
                        ['==', tbl, 0],
                        [
                            progn,
                            ['set!', tbl, [sys, mmap, 0, 262144, 3, 34, -1, 0]],
                            [
                                'if',
                                ['or', ['<=', tbl, 0], ['u>', tbl, -4096]],
                                [progn, ['call-void', "rt_spin_unlock", init_lk], ['sys-void', close, fd], [ret, [nil]]]
                            ],
                            ['store-rel', i64, ['i64->ptr', tp], 0, tbl]
                        ]
                    ],
                    ['call-void', "rt_spin_unlock", init_lk],
                    [
                        'let',
                        [[i, i64, 0], [h, i64, -1]],
                        [
                            while,
                            ['<', i, 4096],
                            [
                                'let',
                                [[lk, i64, [call, "rt_acr_tcp_fd_lock_ptr", i]], [ep, i64, ['+', tbl, [shl, i, 6]]]],
                                ['call-void', "rt_spin_lock", lk],
                                [
                                    'if',
                                    ['==', [load, i64, ['i64->ptr', ep], 8], 0],
                                    [
                                        'let',
                                        [[gen, i64, ['and', ['+', [load, i64, ['i64->ptr', ep], 0], 1], 281474976710655]]],
                                        ['if', ['==', gen, 0], ['set!', gen, 1]],
                                        [store, i64, ['i64->ptr', ep], 0, gen],
                                        [store, i64, ['i64->ptr', ep], 16, 0],
                                        [store, i64, ['i64->ptr', ep], 24, kind],
                                        ['store-rel', i64, ['i64->ptr', ep], 8, ['+', fd, 1]],
                                        ['set!', h, ['or', i, [shl, gen, 12]]]
                                    ]
                                ],
                                ['call-void', "rt_spin_unlock", lk]
                            ],
                            ['if', ['>=', h, 0], [break]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        ['if', ['<', h, 0], [progn, ['sys-void', close, fd], [ret, [nil]]]],
                        [ret, ['fix-word', [shl, h, 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_fd_slot_locked",
            [[h, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', h, 4096], ['u>=', h, 1152921504606846976]], [ret, 0]],
            [
                'let',
                [[tbl, i64, [load, i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [
                    'let*',
                    [[ep, i64, ['+', tbl, [shl, ['and', h, 4095], 6]]], [st, i64, [load, i64, ['i64->ptr', ep], 8]]],
                    [
                        'if',
                        [
                            'or',
                            ['==', ['and', st, 131071], 0],
                            ['!=', ['and', st, 131072], 0],
                            ['!=', [load, i64, ['i64->ptr', ep], 0], [shr, h, 12]]
                        ],
                        [ret, 0]
                    ],
                    [ret, ep]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_fd_live_p",
            [[h, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', h, 4096], ['u>=', h, 1152921504606846976]], [ret, 0]],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [
                    'let*',
                    [
                        [ep, i64, ['+', tbl, [shl, ['and', h, 4095], 6]]],
                        [st, i64, ['load-acq', i64, ['i64->ptr', ep], 8]],
                        [gen, i64, ['load-acq', i64, ['i64->ptr', ep], 0]]
                    ],
                    [
                        ret,
                        [
                            'if',
                            ['and', ['!=', ['and', st, 131071], 0], ['==', ['and', st, 131072], 0], ['==', gen, [shr, h, 12]]],
                            1,
                            0
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_fd_get",
            [[h, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', h, 4096], ['u>=', h, 1152921504606846976]], [ret, -1]],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]]],
                ['if', ['==', tbl, 0], [ret, -1]],
                [
                    'let',
                    [
                        [ep, i64, ['+', tbl, [shl, ['and', h, 4095], 6]]],
                        [want_gen, i64, [shr, h, 12]],
                        [fd_res, i64, -1],
                        [done, i64, 0]
                    ],
                    [
                        while,
                        ['==', done, 0],
                        [
                            'let',
                            [[st, i64, ['load-acq', i64, ['i64->ptr', ep], 8]]],
                            [
                                'if',
                                [
                                    'or',
                                    ['==', ['and', st, 131071], 0],
                                    ['!=', ['and', st, 131072], 0],
                                    ['>=', ['and', [shr, st, 20], 4294967295], 4294967294]
                                ],
                                [ret, -1]
                            ],
                            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ep], 0], want_gen], [ret, -1]],
                            [
                                'let-mv',
                                [[seen, i64], [ok, b1]],
                                [cas, i64, ['i64->ptr', ep], 8, st, ['+', st, 1048576]],
                                [
                                    'if',
                                    ok,
                                    [
                                        'let',
                                        [[g2, i64, ['load-acq', i64, ['i64->ptr', ep], 0]]],
                                        [
                                            'if',
                                            ['==', g2, want_gen],
                                            [progn, ['set!', fd_res, ['-', ['and', st, 131071], 1]], ['set!', done, 1]],
                                            [progn, ['call-void', "rt_acr_tcp_fd_put", ['or', ['and', h, 4095], [shl, g2, 12]]], [ret, -1]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [ret, fd_res]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_fd_take",
            [[h, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[lk, i64, [call, "rt_acr_tcp_fd_lock_ptr", h]]],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[ep, i64, 0], [fd_res, i64, -1], [done, i64, 0]],
                    [
                        while,
                        ['==', done, 0],
                        ['set!', ep, [call, "rt_acr_tcp_fd_slot_locked", h]],
                        ['if', ['==', ep, 0], [progn, ['call-void', "rt_spin_unlock", lk], [ret, -1]]],
                        [
                            'let',
                            [[st, i64, ['load-acq', i64, ['i64->ptr', ep], 8]]],
                            [
                                'let-mv',
                                [[seen, i64], [ok, b1]],
                                [cas, i64, ['i64->ptr', ep], 8, st, ['+', ['or', st, 131072], 1048576]],
                                ['if', ok, [progn, ['set!', fd_res, ['-', ['and', st, 131071], 1]], ['set!', done, 1]]]
                            ]
                        ]
                    ],
                    ['call-void', "rt_spin_unlock", lk],
                    [ret, fd_res]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_fd_put",
            [[h, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['or', ['<', h, 4096], ['u>=', h, 1152921504606846976]], [ret]],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]]],
                ['if', ['==', tbl, 0], [ret]],
                [
                    'let',
                    [[ep, i64, ['+', tbl, [shl, ['and', h, 4095], 6]]], [want_gen, i64, [shr, h, 12]], [done, i64, 0]],
                    [
                        while,
                        ['==', done, 0],
                        [
                            'let*',
                            [[st, i64, ['load-acq', i64, ['i64->ptr', ep], 8]], [refs, i64, ['and', [shr, st, 20], 4294967295]]],
                            [
                                'if',
                                [
                                    'or',
                                    ['==', ['and', st, 131071], 0],
                                    ['==', refs, 0],
                                    ['!=', ['load-acq', i64, ['i64->ptr', ep], 0], want_gen]
                                ],
                                [ret]
                            ],
                            [
                                'if',
                                ['and', ['!=', ['and', st, 131072], 0], ['==', refs, 1]],
                                [
                                    'let',
                                    [
                                        [lk, i64, [call, "rt_acr_tcp_fd_lock_ptr", h]],
                                        [cfd, i64, -1],
                                        [dgram, i64, ['if', ['==', [load, i64, ['i64->ptr', ep], 24], 2], 1, 0]]
                                    ],
                                    ['call-void', "rt_spin_lock", lk],
                                    [
                                        'let*',
                                        [
                                            [st2, i64, ['load-acq', i64, ['i64->ptr', ep], 8]],
                                            [refs2, i64, ['and', [shr, st2, 20], 4294967295]]
                                        ],
                                        [
                                            'if',
                                            [
                                                'or',
                                                ['==', ['and', st2, 131071], 0],
                                                ['==', refs2, 0],
                                                ['!=', [load, i64, ['i64->ptr', ep], 0], want_gen]
                                            ],
                                            ['set!', done, 1],
                                            [
                                                'if',
                                                ['and', ['!=', ['and', st2, 131072], 0], ['==', refs2, 1]],
                                                [
                                                    'let-mv',
                                                    [[seen, i64], [ok, b1]],
                                                    [cas, i64, ['i64->ptr', ep], 8, st2, 0],
                                                    ['if', ok, [progn, ['set!', cfd, ['-', ['and', st2, 131071], 1]], ['set!', done, 1]]]
                                                ],
                                                [
                                                    'let-mv',
                                                    [[seen, i64], [ok, b1]],
                                                    [cas, i64, ['i64->ptr', ep], 8, st2, ['-', st2, 1048576]],
                                                    ['if', ok, ['set!', done, 1]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['call-void', "rt_spin_unlock", lk],
                                    [
                                        'if',
                                        ['>=', cfd, 0],
                                        [progn, ['call-void', "rt_acr_reactor_del_fd", cfd, dgram], ['sys-void', close, cfd]]
                                    ]
                                ],
                                [
                                    'let-mv',
                                    [[seen, i64], [ok, b1]],
                                    [cas, i64, ['i64->ptr', ep], 8, st, ['-', st, 1048576]],
                                    ['if', ok, ['set!', done, 1]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_net_wait_dl",
            [[deadline, i64], [tmo_ms, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [[now, i64, [call, "rt_w1s_now_ns"]]],
                ['if', ['<', now, 0], [ret, -1, -1]],
                [
                    'let',
                    [
                        [
                            dl0,
                            i64,
                            [
                                'if',
                                ['<', deadline, 0],
                                ['+', now, ['*', ['if', ['>', tmo_ms, 86400000], 86400000, tmo_ms], 1000000]],
                                deadline
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[left, i64, ['-', dl0, now]]],
                        ['if', ['<=', left, 0], [ret, -1, -1]],
                        [
                            'let',
                            [[wms, i64, [sdiv, ['+', left, 999999], 1000000]]],
                            [ret, dl0, ['+', now, ['*', ['if', ['<', wms, 1], 1, wms], 1000000]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_connect_wait",
            [[fd, i64], [tmo_ms, i64], [deadline, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [so_err, i64, ['ptr->i64', [alloca, 8]]],
                    [optlen, i64, ['ptr->i64', [alloca, 8]]],
                    [pfd, i64, ['ptr->i64', [alloca, 8]]],
                    [ts, i64, ['ptr->i64', [alloca, 16]]]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[wms, i64, -1]],
                        ['if', ['==', tmo_ms, 0], [ret, 0]],
                        [
                            'if',
                            ['>', tmo_ms, 0],
                            [
                                'let',
                                [[left, i64, ['-', deadline, [call, "rt_w1s_now_ns"]]]],
                                ['if', ['<=', left, 0], [ret, 0]],
                                ['set!', wms, [sdiv, ['+', left, 999999], 1000000]],
                                ['if', ['<', wms, 1], ['set!', wms, 1]]
                            ]
                        ],
                        ['if', ['<=', [call, "rt_acr_reactor_wait_fd", fd, 4, wms], 0], [ret, 0]],
                        [store, i32, ['i64->ptr', so_err], 0, [trunc, i32, 0]],
                        [store, i32, ['i64->ptr', optlen], 0, [trunc, i32, 4]],
                        [
                            impl,
                            [
                                apple,
                                [
                                    'if',
                                    [
                                        'or',
                                        ['<', [call, "rt_pal_getsockopt", fd, 1, 4, so_err, optlen], 0],
                                        ['!=', [zext, i64, [load, i32, ['i64->ptr', so_err], 0]], 0]
                                    ],
                                    [ret, 0]
                                ]
                            ],
                            [
                                portable,
                                [
                                    'if',
                                    [
                                        'or',
                                        ['<', [sys, getsockopt, fd, 1, 4, so_err, optlen], 0],
                                        ['!=', [zext, i64, [load, i32, ['i64->ptr', so_err], 0]], 0]
                                    ],
                                    [ret, 0]
                                ]
                            ]
                        ],
                        [store, i32, ['i64->ptr', pfd], 0, [trunc, i32, fd]],
                        [store, i16, ['i64->ptr', pfd], 4, [trunc, i16, 4]],
                        [store, i16, ['i64->ptr', pfd], 6, [trunc, i16, 0]],
                        [store, i64, ['i64->ptr', ts], 0, 0],
                        [store, i64, ['i64->ptr', ts], 8, 0],
                        [
                            'if',
                            ['>', [sys, ppoll, pfd, 1, ts, 0, 8], 0],
                            [
                                'let',
                                [[rev, i64, [zext, i64, [load, i16, ['i64->ptr', pfd], 6]]]],
                                ['if', ['!=', ['and', rev, 24], 0], [ret, 0]],
                                ['if', ['!=', ['and', rev, 4], 0], [ret, 1]]
                            ]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_listen_publish",
            [[lfd, i64], [salen, i64]],
            '->',
            [val],
            [
                'let',
                [[sa_out_i, i64, ['ptr->i64', [alloca, 32]]], [alen_i, i64, ['ptr->i64', [alloca, 8]]]],
                [memset, ['i64->ptr', sa_out_i], 0, 32],
                [store, i32, ['i64->ptr', alen_i], 0, [trunc, i32, salen]],
                [
                    'if',
                    ['<', [call, "rt_acr_sys_getsockname", lfd, sa_out_i, alen_i], 0],
                    [progn, ['sys-void', close, lfd], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [hi, i64, [zext, i64, [load, i8, ['i64->ptr', sa_out_i], 2]]],
                        [lo, i64, [zext, i64, [load, i8, ['i64->ptr', sa_out_i], 3]]],
                        [bport, i64, ['or', [shl, hi, 8], lo]],
                        [pub, val, [call, "rt_acr_tcp_fd_publish", lfd]]
                    ],
                    ['if', ['==', ['val->i64', pub], 7], [ret, [nil]]],
                    [tailcall, "rt_b_cons", pub, ['fix-word', [shl, bport, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_listen",
            [[port_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[pw, i64, ['val->i64', port_val]]],
                ['if', ['!=', ['and', pw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [raw_p, i64, [sar, pw, 3]],
                        [bind_ip, i64, ['if', ['<', raw_p, 0], 0, 16777343]],
                        [port, i64, ['if', ['<', raw_p, 0], ['-', 0, raw_p], raw_p]]
                    ],
                    ['if', ['or', ['<', port, 0], ['>', port, 65535]], [ret, [nil]]],
                    [
                        'let',
                        [[lfd, i64, [sys, socket, 2, 526337, 0]]],
                        ['if', ['<', lfd, 0], [ret, [nil]]],
                        [
                            'let',
                            [[one_i, i64, ['ptr->i64', [alloca, 8]]], [sa_i, i64, ['ptr->i64', [alloca, 16]]]],
                            [store, i32, ['i64->ptr', one_i], 0, [trunc, i32, 1]],
                            ['sys-void', setsockopt, lfd, 1, 2, one_i, 4],
                            [memset, ['i64->ptr', sa_i], 0, 16],
                            [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 2]],
                            [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                            [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]],
                            [store, i32, ['i64->ptr', sa_i], 4, [trunc, i32, bind_ip]],
                            ['if', ['<', [sys, bind, lfd, sa_i, 16], 0], [progn, ['sys-void', close, lfd], [ret, [nil]]]],
                            ['if', ['<', [sys, listen, lfd, 1024], 0], [progn, ['sys-void', close, lfd], [ret, [nil]]]],
                            [tailcall, "rt_acr_tcp_listen_publish", lfd, 16]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_listen_reuseport",
            [[port_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[pw, i64, ['val->i64', port_val]]],
                ['if', ['!=', ['and', pw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [raw_p, i64, [sar, pw, 3]],
                        [bind_ip, i64, ['if', ['<', raw_p, 0], 0, 16777343]],
                        [port, i64, ['if', ['<', raw_p, 0], ['-', 0, raw_p], raw_p]]
                    ],
                    ['if', ['or', ['<', port, 0], ['>', port, 65535]], [ret, [nil]]],
                    [
                        'let',
                        [[lfd, i64, [sys, socket, 2, 526337, 0]]],
                        ['if', ['<', lfd, 0], [ret, [nil]]],
                        [
                            'let',
                            [[one_i, i64, ['ptr->i64', [alloca, 8]]], [sa_i, i64, ['ptr->i64', [alloca, 16]]]],
                            [store, i32, ['i64->ptr', one_i], 0, [trunc, i32, 1]],
                            ['sys-void', setsockopt, lfd, 1, 2, one_i, 4],
                            [
                                'if',
                                ['<', [sys, setsockopt, lfd, 1, 15, one_i, 4], 0],
                                [progn, ['sys-void', close, lfd], [ret, [nil]]]
                            ],
                            [memset, ['i64->ptr', sa_i], 0, 16],
                            [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 2]],
                            [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                            [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]],
                            [store, i32, ['i64->ptr', sa_i], 4, [trunc, i32, bind_ip]],
                            ['if', ['<', [sys, bind, lfd, sa_i, 16], 0], [progn, ['sys-void', close, lfd], [ret, [nil]]]],
                            ['if', ['<', [sys, listen, lfd, 1024], 0], [progn, ['sys-void', close, lfd], [ret, [nil]]]],
                            [tailcall, "rt_acr_tcp_listen_publish", lfd, 16]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp6_listen_reuseport",
            [[port_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[pw, i64, ['val->i64', port_val]]],
                ['if', ['!=', ['and', pw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [raw_p, i64, [sar, pw, 3]],
                        [loopback, i64, ['if', ['<', raw_p, 0], 0, 1]],
                        [port, i64, ['if', ['<', raw_p, 0], ['-', 0, raw_p], raw_p]]
                    ],
                    ['if', ['or', ['<', port, 0], ['>', port, 65535]], [ret, [nil]]],
                    [
                        'let',
                        [[lfd, i64, [sys, socket, 10, 526337, 0]]],
                        ['if', ['<', lfd, 0], [ret, [nil]]],
                        [
                            'let',
                            [[one_i, i64, ['ptr->i64', [alloca, 8]]], [sa_i, i64, ['ptr->i64', [alloca, 32]]]],
                            [store, i32, ['i64->ptr', one_i], 0, [trunc, i32, 1]],
                            ['sys-void', setsockopt, lfd, 1, 2, one_i, 4],
                            [
                                'if',
                                ['<', [sys, setsockopt, lfd, 1, 15, one_i, 4], 0],
                                [progn, ['sys-void', close, lfd], [ret, [nil]]]
                            ],
                            [memset, ['i64->ptr', sa_i], 0, 28],
                            [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 10]],
                            [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                            [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]],
                            ['if', ['!=', loopback, 0], [store, i8, ['i64->ptr', sa_i], 23, [trunc, i8, 1]]],
                            ['if', ['<', [sys, bind, lfd, sa_i, 28], 0], [progn, ['sys-void', close, lfd], [ret, [nil]]]],
                            ['if', ['<', [sys, listen, lfd, 1024], 0], [progn, ['sys-void', close, lfd], [ret, [nil]]]],
                            [tailcall, "rt_acr_tcp_listen_publish", lfd, 28]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_accept",
            [[lfd_val, val], [timeout_ms_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[lw, i64, ['val->i64', lfd_val]], [tw, i64, ['val->i64', timeout_ms_val]]],
                [
                    'if',
                    ['or', ['!=', ['and', lw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [lh, i64, [sar, lw, 3]],
                        [lfd, i64, [call, "rt_acr_tcp_fd_get", lh]],
                        [tmo_ms, i64, [sar, tw, 3]],
                        [deadline, i64, -1],
                        [cfd, i64, -1]
                    ],
                    ['if', ['<', lfd, 0], [ret, [nil]]],
                    [
                        while,
                        ['==', 1, 1],
                        ['set!', cfd, [sys, accept4, lfd, 0, 0, 526336]],
                        ['if', ['==', cfd, -4], [continue]],
                        ['if', ['>=', cfd, 0], [break]],
                        ['if', ['!=', cfd, -11], [break]],
                        ['if', ['==', tmo_ms, 0], [break]],
                        [
                            'let',
                            [[wdl, i64, -1]],
                            [
                                'if',
                                ['>', tmo_ms, 0],
                                [
                                    'let-mv',
                                    [[d2, i64], [w2, i64]],
                                    [call, "rt_acr_net_wait_dl", deadline, tmo_ms],
                                    ['set!', deadline, d2],
                                    ['set!', wdl, w2]
                                ]
                            ],
                            ['if', ['and', ['>', tmo_ms, 0], ['<', wdl, 0]], [break]],
                            ['if', ['<=', [call, "rt_acr_reactor_wait_fd_dl", lfd, 1, wdl, ['+', lh, 1]], 0], [break]]
                        ]
                    ],
                    ['call-void', "rt_acr_tcp_fd_put", lh],
                    ['if', ['<', cfd, 0], [ret, [nil]]],
                    [
                        'let',
                        [[one_i, i64, ['ptr->i64', [alloca, 8]]]],
                        [store, i32, ['i64->ptr', one_i], 0, [trunc, i32, 1]],
                        ['sys-void', setsockopt, cfd, 6, 1, one_i, 4],
                        [tailcall, "rt_acr_tcp_fd_publish_stream", cfd]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_connect",
            [[host_str, val], [port_val, val], [timeout_ms_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [
                    [hw, i64, ['val->i64', host_str]],
                    [pw, i64, ['val->i64', port_val]],
                    [tw, i64, ['val->i64', timeout_ms_val]]
                ],
                ['if', ['!=', ['and', hw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['or', ['!=', ['and', pw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [ho, i64, ['-', hw, 2]],
                        [hlen, i64, [load, i64, ['i64->ptr', ho], 8]],
                        [port, i64, [sar, pw, 3]],
                        [tmo_ms, i64, [sar, tw, 3]]
                    ],
                    ['if', ['or', ['<', port, 1], ['>', port, 65535]], [ret, [nil]]],
                    [
                        'let',
                        [[ip, i64, [call, "rt_w2p_parse_ipv4", ['+', ho, 16], hlen]]],
                        ['if', ['<', ip, 0], [ret, [nil]]],
                        [
                            'let',
                            [[fd, i64, [sys, socket, 2, 526337, 0]]],
                            ['if', ['<', fd, 0], [ret, [nil]]],
                            [
                                'let',
                                [
                                    [one_i, i64, ['ptr->i64', [alloca, 8]]],
                                    [sa_i, i64, ['ptr->i64', [alloca, 16]]],
                                    [deadline, i64, -1]
                                ],
                                [store, i32, ['i64->ptr', one_i], 0, [trunc, i32, 1]],
                                ['sys-void', setsockopt, fd, 6, 1, one_i, 4],
                                [memset, ['i64->ptr', sa_i], 0, 16],
                                [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 2]],
                                [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                                [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]],
                                [store, i32, ['i64->ptr', sa_i], 4, [trunc, i32, ip]],
                                [
                                    'if',
                                    ['>', tmo_ms, 0],
                                    [
                                        'let',
                                        [[now, i64, [call, "rt_w1s_now_ns"]]],
                                        ['if', ['<', now, 0], [progn, ['sys-void', close, fd], [ret, [nil]]]],
                                        [
                                            'let',
                                            [[tc, i64, ['if', ['>', tmo_ms, 86400000], 86400000, tmo_ms]]],
                                            ['set!', deadline, ['+', now, ['*', tc, 1000000]]]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[rc, i64, [sys, connect, fd, sa_i, 16]]],
                                    ['if', ['==', rc, 0], [tailcall, "rt_acr_tcp_fd_publish_stream", fd]],
                                    [
                                        'if',
                                        ['or', ['==', rc, -115], ['==', rc, -114], ['==', rc, -4]],
                                        [
                                            progn,
                                            [
                                                'if',
                                                ['==', [call, "rt_acr_connect_wait", fd, tmo_ms, deadline], 0],
                                                [progn, ['sys-void', close, fd], [ret, [nil]]]
                                            ],
                                            [tailcall, "rt_acr_tcp_fd_publish_stream", fd]
                                        ]
                                    ],
                                    ['sys-void', close, fd],
                                    [ret, [nil]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_read",
            [[fd_val, val], [max_bytes_val, val], [timeout_ms_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [
                    [fw, i64, ['val->i64', fd_val]],
                    [mw, i64, ['val->i64', max_bytes_val]],
                    [tw, i64, ['val->i64', timeout_ms_val]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', fw, 7], 0], ['!=', ['and', mw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[max_b, i64, [sar, mw, 3]], [tmo_ms, i64, [sar, tw, 3]], [th, i64, [sar, fw, 3]]],
                    ['if', ['or', ['<', max_b, 0], ['>', max_b, 16777216]], [ret, [nil]]],
                    [
                        'let',
                        [[fd, i64, [call, "rt_acr_tcp_fd_get", th]]],
                        ['if', ['<', fd, 0], [ret, [nil]]],
                        [
                            'if',
                            ['==', max_b, 0],
                            [progn, ['call-void', "rt_acr_tcp_fd_put", th], [ret, [data, "acr_d_reactor_empty"]]]
                        ],
                        [
                            'let*',
                            [
                                [sbuf, i64, ['ptr->i64', [alloca, 4096]]],
                                [buf, i64, 0],
                                [mcap, i64, 0],
                                [deadline, i64, -1],
                                [rc, i64, -1],
                                [
                                    tslot,
                                    i64,
                                    [
                                        '+',
                                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                                        [shl, ['and', th, 4095], 6]
                                    ]
                                ],
                                [epp, i64, [call, "rt_acr_reactor_fdep_ptr", fd]],
                                [dtok, i64, [load, i64, ['i64->ptr', tslot], 16]],
                                [wtok, i64, ['if', ['and', ['!=', dtok, 0], ['!=', epp, 0], ['!=', tmo_ms, 0]], dtok, 0]],
                                [dlp, i64, ['ptr->i64', [alloca, 8]]],
                                [rel_used, i64, 0]
                            ],
                            ['if', ['!=', dtok, 0], [store, i64, ['i64->ptr', tslot], 16, 0]],
                            [
                                'if',
                                ['<=', max_b, 4096],
                                ['set!', buf, sbuf],
                                [
                                    'let*',
                                    [[cap, i64, ['and', ['+', max_b, 4095], -4096]], [m, i64, [sys, mmap, 0, cap, 3, 34, -1, 0]]],
                                    [
                                        'if',
                                        ['or', ['<=', m, 0], ['u>', m, -4096]],
                                        [progn, ['call-void', "rt_acr_tcp_fd_put", th], [ret, [nil]]]
                                    ],
                                    ['set!', buf, m],
                                    ['set!', mcap, cap]
                                ]
                            ],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let',
                                    [[e0, i64, ['if', ['==', epp, 0], 0, [zext, i64, ['load-acq', i32, ['i64->ptr', epp], 0]]]]],
                                    ['set!', rc, ['if', ['!=', wtok, 0], -11, [sys, recvfrom, fd, buf, max_b, 64, 0, 0]]],
                                    ['if', ['==', rc, -4], [continue]],
                                    [
                                        'if',
                                        ['!=', rc, -11],
                                        [
                                            progn,
                                            [
                                                'if',
                                                [
                                                    'and',
                                                    ['>', rc, 0],
                                                    ['<', rc, max_b],
                                                    ['!=', epp, 0],
                                                    ['<', e0, 2147483648],
                                                    ['==', [load, i64, ['i64->ptr', tslot], 24], 1]
                                                ],
                                                [store, i64, ['i64->ptr', tslot], 16, ['+', e0, 1]]
                                            ],
                                            [break]
                                        ]
                                    ]
                                ],
                                ['if', ['==', tmo_ms, 0], [break]],
                                [
                                    'let',
                                    [[wdl, i64, -1], [tk, i64, wtok], [relp, i64, 0]],
                                    ['set!', wtok, 0],
                                    [
                                        'if',
                                        ['>', tmo_ms, 0],
                                        [
                                            'if',
                                            ['==', rel_used, 0],
                                            [
                                                progn,
                                                ['set!', rel_used, 1],
                                                [
                                                    store,
                                                    i64,
                                                    ['i64->ptr', dlp],
                                                    0,
                                                    ['*', ['if', ['>', tmo_ms, 86400000], 86400000, tmo_ms], 1000000]
                                                ],
                                                ['set!', relp, dlp]
                                            ],
                                            [
                                                'let-mv',
                                                [[d2, i64], [w2, i64]],
                                                [call, "rt_acr_net_wait_dl", deadline, tmo_ms],
                                                ['set!', deadline, d2],
                                                ['set!', wdl, w2]
                                            ]
                                        ]
                                    ],
                                    ['if', ['and', ['>', tmo_ms, 0], ['==', relp, 0], ['<', wdl, 0]], [break]],
                                    [
                                        'let',
                                        [
                                            [
                                                wr,
                                                i64,
                                                [
                                                    'if',
                                                    ['!=', relp, 0],
                                                    [call, "rt_acr_reactor_wait_fd_rel", fd, 1, relp, ['+', th, 1], tk],
                                                    [
                                                        'if',
                                                        ['==', tk, 0],
                                                        [call, "rt_acr_reactor_wait_fd_dl", fd, 1, wdl, ['+', th, 1]],
                                                        [call, "rt_acr_reactor_wait_fd_tok", fd, 1, wdl, ['+', th, 1], tk]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['!=', relp, 0],
                                            ['let', [[d, i64, [load, i64, ['i64->ptr', dlp], 0]]], ['if', ['>', d, 0], ['set!', deadline, d]]]
                                        ],
                                        ['if', ['<=', wr, 0], [break]]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['==', rc, 0], ['!=', ['and', ['load-acq', i64, ['i64->ptr', tslot], 8], 131072], 0]],
                                ['set!', rc, -1]
                            ],
                            ['call-void', "rt_acr_tcp_fd_put", th],
                            [
                                'if',
                                ['<=', rc, 0],
                                [
                                    progn,
                                    ['if', ['>', mcap, 0], ['sys-void', munmap, buf, mcap]],
                                    [ret, ['if', ['==', rc, 0], [data, "acr_d_reactor_empty"], [nil]]]
                                ]
                            ],
                            [
                                'let',
                                [[out, val, [call, "rt_w1s_str_from_buf", buf, rc]]],
                                ['if', ['>', mcap, 0], ['sys-void', munmap, buf, mcap]],
                                [ret, out]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_write",
            [[fd_val, val], [data_str, val], [timeout_ms_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [
                    [fw, i64, ['val->i64', fd_val]],
                    [dw, i64, ['val->i64', data_str]],
                    [tw, i64, ['val->i64', timeout_ms_val]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', fw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['==', ['and', dw, 7], 5],
                    [tailcall, "rt_acr_tcp_xfer", fd_val, data_str, timeout_ms_val, 0]
                ],
                ['if', ['!=', ['and', dw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [th, i64, [sar, fw, 3]],
                        [fd, i64, [call, "rt_acr_tcp_fd_get", th]],
                        [tmo_ms, i64, [sar, tw, 3]],
                        [slen, i64, [load, i64, ['i64->ptr', ['-', dw, 2]], 8]],
                        [deadline, i64, -1],
                        [off, i64, 0],
                        [ok, i64, 1]
                    ],
                    ['if', ['<', fd, 0], [ret, [nil]]],
                    [
                        while,
                        ['<', off, slen],
                        [
                            'let*',
                            [
                                [p, i64, ['+', ['+', ['-', ['val->i64', data_str], 2], 16], off]],
                                [rc, i64, [sys, sendto, fd, p, ['-', slen, off], 16448, 0, 0]]
                            ],
                            ['if', ['==', rc, -4], [continue]],
                            [
                                'if',
                                ['==', rc, -11],
                                [
                                    'let',
                                    [[wdl, i64, -1]],
                                    ['if', ['==', tmo_ms, 0], [progn, ['set!', ok, 0], [break]]],
                                    [
                                        'if',
                                        ['>', tmo_ms, 0],
                                        [
                                            'let-mv',
                                            [[d2, i64], [w2, i64]],
                                            [call, "rt_acr_net_wait_dl", deadline, tmo_ms],
                                            ['set!', deadline, d2],
                                            ['set!', wdl, w2]
                                        ]
                                    ],
                                    ['if', ['and', ['>', tmo_ms, 0], ['<', wdl, 0]], [progn, ['set!', ok, 0], [break]]],
                                    [
                                        'if',
                                        ['<=', [call, "rt_acr_reactor_wait_fd_dl", fd, 4, wdl, ['+', th, 1]], 0],
                                        [progn, ['set!', ok, 0], [break]]
                                    ],
                                    [continue]
                                ]
                            ],
                            ['if', ['<=', rc, 0], [progn, ['set!', ok, 0], [break]]],
                            ['set!', off, ['+', off, rc]]
                        ]
                    ],
                    ['call-void', "rt_acr_tcp_fd_put", th],
                    [ret, ['if', ['!=', ok, 0], ['fix-word', [shl, off, 3]], [nil]]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_sendfile",
            [[fd_val, val], [spec, val], [timeout_ms_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            ['call-void', "rt_w1s_chk_cap", 2],
            [
                'let',
                [
                    [fw, i64, ['val->i64', fd_val]],
                    [sw, i64, ['val->i64', spec]],
                    [tw, i64, ['val->i64', timeout_ms_val]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', fw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', sw, 7], 5], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [tailcall, "rt_acr_tcp_xfer", fd_val, spec, timeout_ms_val, 1]
            ]
        ],
        [
            routine,
            "rt_acr_xfer_live",
            [[act, i64], [deadline, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2], [ret, 0]],
            ['if', ['<', deadline, 0], [ret, 1]],
            [
                'let',
                [[now, i64, [call, "rt_w1s_now_ns"]]],
                [ret, ['if', ['or', ['<', now, 0], ['>=', now, deadline]], 0, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_xfer_deadline",
            [[tmo_ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<=', tmo_ms, 0], [ret, -1]],
            [
                'let',
                [[now, i64, [call, "rt_w1s_now_ns"]]],
                ['if', ['<', now, 0], [ret, 0]],
                [ret, ['+', now, ['*', ['if', ['>', tmo_ms, 86400000], 86400000, tmo_ms], 1000000]]]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_xfer",
            [[fd_val, val], [spec, val], [timeout_ms_val, val], [allow_file, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [fw, i64, ['val->i64', fd_val]],
                    [sw, i64, ['val->i64', spec]],
                    [tw, i64, ['val->i64', timeout_ms_val]],
                    [so, i64, ['-', sw, 5]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', [load, i64, ['i64->ptr', so], 0], 248], 104],
                        ['!=', [load, i64, ['i64->ptr', so], 8], 5]
                    ],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'let',
                    [
                        [e0, i64, [load, i64, ['i64->ptr', so], 16]],
                        [e1, i64, [load, i64, ['i64->ptr', so], 24]],
                        [e2, i64, [load, i64, ['i64->ptr', so], 32]],
                        [e3, i64, [load, i64, ['i64->ptr', so], 40]],
                        [e4, i64, [load, i64, ['i64->ptr', so], 48]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['!=', ['and', e0, 7], 0],
                            ['!=', ['and', e1, 7], 2],
                            ['!=', ['and', e2, 7], 0],
                            ['!=', ['and', e3, 7], 0],
                            ['!=', ['and', e4, 7], 2]
                        ],
                        [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [
                            [op, i64, [sar, e0, 3]],
                            [th, i64, [sar, fw, 3]],
                            [tmo_ms, i64, [sar, tw, 3]],
                            [a, i64, [sar, e2, 3]],
                            [b, i64, [sar, e3, 3]]
                        ],
                        ['if', ['!=', ['if', ['==', op, 1], 1, 0], allow_file], [ret, [nil]]],
                        ['if', ['==', op, 3], [ret, ['fix-word', [shl, [call, "rt_acr_uring_probe"], 3]]]],
                        ['if', ['==', op, 4], [ret, ['fix-word', [shl, [call, "rt_acr_uring_shards"], 3]]]],
                        ['if', ['==', op, 5], [ret, ['fix-word', [shl, [call, "rt_acr_uring_test_stat", a], 3]]]],
                        [
                            'if',
                            ['==', op, 6],
                            [
                                'let',
                                [[fd, i64, [call, "rt_acr_tcp_fd_get", th]]],
                                ['if', ['<', fd, 0], [ret, [nil]]],
                                [
                                    'let',
                                    [[rc, i64, [sys, shutdown, fd, 1]]],
                                    ['call-void', "rt_acr_tcp_fd_put", th],
                                    [ret, ['if', ['<', rc, 0], [nil], ['fix-word', 0]]]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['==', op, 1],
                            [
                                progn,
                                ['call-void', "rt_w1s_chk_cap", 2],
                                [
                                    'let*',
                                    [
                                        [po, i64, ['-', [load, i64, ['i64->ptr', ['-', ['val->i64', spec], 5]], 24], 2]],
                                        [plen, i64, [load, i64, ['i64->ptr', po], 8]],
                                        [pstack, i64, ['ptr->i64', [alloca, 4096]]]
                                    ],
                                    ['if', ['or', ['<', a, 0], ['<=', plen, 0], ['>=', plen, 4096]], [ret, ['fix-word', -8]]],
                                    [
                                        'let-mv',
                                        [[cpath, i64], ['_pcap', i64]],
                                        [call, "rt_acr_dio_detach_cstr", ['+', po, 16], plen, pstack],
                                        ['if', ['==', cpath, 0], [ret, ['fix-word', -8]]],
                                        [
                                            'let*',
                                            [
                                                [deadline, i64, [call, "rt_acr_xfer_deadline", tmo_ms]],
                                                [act, i64, [call, "rt_acr_current_actor"]],
                                                [fd, i64, [call, "rt_acr_tcp_fd_get", th]]
                                            ],
                                            ['if', ['<', fd, 0], [ret, [nil]]],
                                            [
                                                'let-mv',
                                                [[ffd, i64], ['rem', i64]],
                                                [call, "rt_acr_tcp_file_open", cpath, a, b],
                                                [
                                                    'let',
                                                    [
                                                        [
                                                            xlen,
                                                            i64,
                                                            [load, i64, ['i64->ptr', ['-', [load, i64, ['i64->ptr', ['-', ['val->i64', spec], 5]], 48], 2]], 8]
                                                        ]
                                                    ],
                                                    ['if', ['<', ffd, 0], [progn, ['call-void', "rt_acr_tcp_fd_put", th], [ret, ['fix-word', -8]]]],
                                                    [
                                                        'if',
                                                        ['>=', ['+', 'rem', xlen], 1152921504606846976],
                                                        [progn, ['sys-void', close, ffd], ['call-void', "rt_acr_tcp_fd_put", th], [ret, ['fix-word', -8]]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['==', [call, "rt_acr_xfer_live", act, deadline], 0],
                                                        [progn, ['sys-void', close, ffd], ['call-void', "rt_acr_tcp_fd_put", th], [ret, [nil]]]
                                                    ],
                                                    [
                                                        'let',
                                                        [[off, i64, 0], [ok, i64, 1]],
                                                        [
                                                            while,
                                                            ['<', off, xlen],
                                                            ['if', ['==', [call, "rt_acr_xfer_live", act, deadline], 0], [progn, ['set!', ok, 0], [break]]],
                                                            [
                                                                'let*',
                                                                [
                                                                    [xs, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', spec], 5]], 48]],
                                                                    [p, i64, ['+', ['+', ['-', xs, 2], 16], off]],
                                                                    [left, i64, ['-', xlen, off]],
                                                                    [chunk, i64, ['if', ['>', left, 262144], 262144, left]],
                                                                    [
                                                                        rc,
                                                                        i64,
                                                                        [sys, sendto, fd, p, chunk, ['if', ['or', ['>', 'rem', 0], ['<', chunk, left]], 49216, 16448], 0, 0]
                                                                    ]
                                                                ],
                                                                ['if', ['==', rc, -4], [continue]],
                                                                [
                                                                    'if',
                                                                    ['==', rc, -11],
                                                                    [
                                                                        progn,
                                                                        ['if', ['==', tmo_ms, 0], [progn, ['set!', ok, 0], [break]]],
                                                                        [
                                                                            'let-mv',
                                                                            [[wr, i64], [d2, i64]],
                                                                            [call, "rt_acr_reactor_wait_op", fd, 4, deadline, tmo_ms, ['+', th, 1], 0],
                                                                            ['set!', deadline, d2],
                                                                            ['if', ['<=', wr, 0], [progn, ['set!', ok, 0], [break]]]
                                                                        ],
                                                                        [continue]
                                                                    ]
                                                                ],
                                                                ['if', ['<=', rc, 0], [progn, ['set!', ok, 0], [break]]],
                                                                ['set!', off, ['+', off, rc]]
                                                            ]
                                                        ],
                                                        [
                                                            'let',
                                                            [[stp, i64, ['ptr->i64', [alloca, 16]]]],
                                                            [store, i64, ['i64->ptr', stp], 0, a],
                                                            [store, i64, ['i64->ptr', stp], 8, deadline],
                                                            [
                                                                'let',
                                                                [
                                                                    [
                                                                        sent,
                                                                        i64,
                                                                        ['if', ['!=', ok, 0], [call, "rt_acr_tcp_sendfile_impl", th, fd, ffd, 'rem', tmo_ms, stp], -1]
                                                                    ]
                                                                ],
                                                                ['sys-void', close, ffd],
                                                                ['call-void', "rt_acr_tcp_fd_put", th],
                                                                [ret, ['if', ['<', sent, 0], [nil], ['fix-word', [shl, ['+', off, sent], 3]]]]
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
                            'if',
                            ['==', op, 2],
                            [
                                'let',
                                [[fd, i64, [call, "rt_acr_tcp_fd_get", th]]],
                                ['if', ['<', fd, 0], [ret, [nil]]],
                                [
                                    'let',
                                    [[sfd, i64, ['if', ['==', a, th], -1, [call, "rt_acr_tcp_fd_get", a]]]],
                                    ['if', ['<', sfd, 0], [progn, ['call-void', "rt_acr_tcp_fd_put", th], [ret, [nil]]]],
                                    [
                                        'let',
                                        [[tot, i64, [call, "rt_acr_tcp_splice_impl", th, fd, a, sfd, b, tmo_ms]]],
                                        ['call-void', "rt_acr_tcp_fd_put", a],
                                        ['call-void', "rt_acr_tcp_fd_put", th],
                                        [ret, ['if', ['<', tot, 0], [nil], ['fix-word', [shl, tot, 3]]]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, [nil]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_file_open",
            [[cpath, i64], [off, i64], [cnt, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [nofollow, i64, ['if', ['==', ['arch-id'], 0], 131072, 32768]],
                    [oflags, i64, ['or', 526336, ['if', ['==', ['tc-load', sandbox], 2], nofollow, 0]]],
                    [ffd, i64, [sys, openat, -100, cpath, oflags, 0]]
                ],
                ['if', ['<', ffd, 0], [ret, -1, 0]],
                [
                    'let*',
                    [
                        [st_i, i64, ['ptr->i64', [alloca, 48]]],
                        [src, i64, [call, "rt_acr_dio_stat_fd", ffd, st_i]],
                        [mode, i64, ['if', ['<', src, 0], 0, [load, i64, ['i64->ptr', st_i], 0]]],
                        [fsize, i64, ['if', ['<', src, 0], 0, [load, i64, ['i64->ptr', st_i], 8]]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['<', src, 0],
                            ['!=', ['and', mode, 61440], 32768],
                            ['<', fsize, 0],
                            ['>=', fsize, 1152921504606846976],
                            ['>', off, fsize],
                            ['and', ['>=', cnt, 0], ['>', cnt, ['-', fsize, off]]]
                        ],
                        [progn, ['sys-void', close, ffd], [ret, -1, 0]]
                    ],
                    [ret, ffd, ['if', ['<', cnt, 0], ['-', fsize, off], cnt]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_sendfile_impl",
            [[th, i64], [fd, i64], [ffd, i64], [rem0, i64], [tmo_ms, i64], [stp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [offp, i64, stp],
                    [act, i64, [call, "rt_acr_current_actor"]],
                    ['rem', i64, rem0],
                    [tot, i64, 0],
                    [deadline, i64, [load, i64, ['i64->ptr', stp], 8]],
                    [ok, i64, 1]
                ],
                [
                    while,
                    ['>', 'rem', 0],
                    ['if', ['==', [call, "rt_acr_xfer_live", act, deadline], 0], [progn, ['set!', ok, 0], [break]]],
                    [
                        'let',
                        [
                            [
                                rc,
                                i64,
                                [call, "rt_acr_sys_sendfile", fd, ffd, offp, ['if', ['>', 'rem', 1048576], 1048576, 'rem']]
                            ]
                        ],
                        ['if', ['==', rc, -4], [continue]],
                        [
                            'if',
                            ['==', rc, -11],
                            [
                                progn,
                                ['if', ['==', tmo_ms, 0], [progn, ['set!', ok, 0], [break]]],
                                [
                                    'let-mv',
                                    [[wr, i64], [d2, i64]],
                                    [call, "rt_acr_reactor_wait_op", fd, 4, deadline, tmo_ms, ['+', th, 1], 0],
                                    ['set!', deadline, d2],
                                    ['if', ['<=', wr, 0], [progn, ['set!', ok, 0], [break]]]
                                ],
                                [continue]
                            ]
                        ],
                        ['if', ['==', rc, 0], [break]],
                        ['if', ['<', rc, 0], [progn, ['set!', ok, 0], [break]]],
                        ['set!', tot, ['+', tot, rc]],
                        ['set!', 'rem', ['-', 'rem', rc]]
                    ]
                ],
                [
                    'if',
                    ['and', ['!=', ok, 0], ['==', [call, "rt_acr_xfer_live", act, deadline], 0]],
                    ['set!', ok, 0]
                ],
                [ret, ['if', ['!=', ok, 0], tot, -1]]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_splice_impl",
            [[th, i64], [fd, i64], [sh, i64], [sfd, i64], [cnt, i64], [tmo_ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [pfds, i64, ['ptr->i64', [alloca, 8]]],
                    [deadline, i64, [call, "rt_acr_xfer_deadline", tmo_ms]],
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [prc, i64, [sys, pipe2, pfds, 526336]]
                ],
                ['if', ['<', prc, 0], [ret, -1]],
                [
                    'let',
                    [
                        [pr, i64, [zext, i64, [load, i32, ['i64->ptr', pfds], 0]]],
                        [pw, i64, [zext, i64, [load, i32, ['i64->ptr', pfds], 4]]],
                        [tot, i64, 0],
                        [since, i64, 0],
                        [inpipe, i64, 0],
                        [eof, i64, 0],
                        [ok, i64, 1]
                    ],
                    [
                        while,
                        ['!=', ok, 0],
                        ['if', ['==', [call, "rt_acr_xfer_live", act, deadline], 0], [progn, ['set!', ok, 0], [break]]],
                        ['if', ['>=', since, 65536], ['set!', since, 0]],
                        [
                            'if',
                            ['==', inpipe, 0],
                            [
                                progn,
                                ['if', ['or', ['!=', eof, 0], ['and', ['>=', cnt, 0], ['>=', tot, cnt]]], [break]],
                                [
                                    'let',
                                    [[want, i64, ['if', ['or', ['<', cnt, 0], ['>', ['-', cnt, tot], 65536]], 65536, ['-', cnt, tot]]]],
                                    [
                                        'let',
                                        [[rc, i64, [call, "rt_acr_sys_splice", sfd, 0, pw, 0, want, 3]]],
                                        ['if', ['==', rc, -4], [continue]],
                                        [
                                            'if',
                                            ['==', rc, -11],
                                            [
                                                progn,
                                                ['if', ['==', tmo_ms, 0], [progn, ['set!', ok, 0], [break]]],
                                                [
                                                    'let-mv',
                                                    [[wr, i64], [d2, i64]],
                                                    [call, "rt_acr_reactor_wait_op", sfd, 1, deadline, tmo_ms, ['+', sh, 1], ['+', th, 1]],
                                                    ['set!', deadline, d2],
                                                    ['if', ['<=', wr, 0], ['set!', ok, 0]]
                                                ],
                                                [continue]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', rc, 0],
                                            [
                                                'if',
                                                ['or', ['==', [call, "rt_acr_tcp_fd_live_p", sh], 0], ['==', [call, "rt_acr_tcp_fd_live_p", th], 0]],
                                                [progn, ['set!', ok, 0], [break]],
                                                [progn, ['set!', eof, 1], [continue]]
                                            ]
                                        ],
                                        ['if', ['<', rc, 0], [progn, ['set!', ok, 0], [break]]],
                                        ['set!', inpipe, rc]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[rc, i64, [call, "rt_acr_sys_splice", pr, 0, fd, 0, inpipe, 3]]],
                                ['if', ['==', rc, -4], [continue]],
                                [
                                    'if',
                                    ['==', rc, -11],
                                    [
                                        progn,
                                        ['if', ['==', tmo_ms, 0], [progn, ['set!', ok, 0], [break]]],
                                        [
                                            'let-mv',
                                            [[wr, i64], [d2, i64]],
                                            [call, "rt_acr_reactor_wait_op", fd, 4, deadline, tmo_ms, ['+', th, 1], ['+', sh, 1]],
                                            ['set!', deadline, d2],
                                            ['if', ['<=', wr, 0], ['set!', ok, 0]]
                                        ],
                                        [continue]
                                    ]
                                ],
                                ['if', ['<=', rc, 0], [progn, ['set!', ok, 0], [break]]],
                                ['set!', inpipe, ['-', inpipe, rc]],
                                ['set!', since, ['+', since, rc]],
                                ['set!', tot, ['+', tot, rc]]
                            ]
                        ]
                    ],
                    ['sys-void', close, pr],
                    ['sys-void', close, pw],
                    [ret, ['if', ['!=', ok, 0], tot, -1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_probe",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [android, [ret, -38]],
                [
                    portable,
                    [
                        'let',
                        [[params, i64, ['ptr->i64', [alloca, 128]]], [i, i64, 0]],
                        [while, ['<', i, 128], [store, i64, ['i64->ptr', ['+', params, i]], 0, 0], ['set!', i, ['+', i, 8]]],
                        [
                            'let',
                            [[rfd, i64, [call, "rt_acr_sys_io_uring_setup", 4, params]]],
                            ['if', ['<', rfd, 0], [ret, rfd]],
                            ['sys-void', close, rfd],
                            [ret, 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_close",
            [[fd_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[fw, i64, ['val->i64', fd_val]]],
                ['if', ['!=', ['and', fw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [[th, i64, [sar, fw, 3]], [fd, i64, [call, "rt_acr_tcp_fd_take", th]]],
                    ['if', ['<', fd, 0], [ret, [nil]]],
                    ['call-void', "rt_acr_reactor_cancel_key_fd", ['+', th, 1], fd],
                    ['sys-void', shutdown, fd, 2],
                    ['call-void', "rt_acr_tcp_fd_put", th],
                    [ret, [true]]
                ]
            ]
        ]
    ].

%% Return Alien-S v2 routines for IPv6 parsing/formatting, IPv6 TCP, and non-blocking UDP.
% local
xa_acr_reactor_v6_udp_routines() ->
    [
        [
            routine,
            "rt_acr_parse_ipv6",
            [[s_ptr, i64], [slen, i64], [out16, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['==', slen, 9],
                [
                    'let',
                    [[lc, i64, ['val->i64', [data, "acr_d_reactor_localhost"]]], [eq_p, i64, 1], [k, i64, 0]],
                    [
                        while,
                        ['<', k, 9],
                        [
                            'if',
                            [
                                '!=',
                                [zext, i64, [load, i8, ['i64->ptr', s_ptr], k]],
                                [zext, i64, [load, i8, ['i64->ptr', lc], k]]
                            ],
                            [progn, ['set!', eq_p, 0], [break]]
                        ],
                        ['set!', k, ['+', k, 1]]
                    ],
                    [
                        'if',
                        ['!=', eq_p, 0],
                        [
                            progn,
                            [memset, ['i64->ptr', out16], 0, 16],
                            [store, i8, ['i64->ptr', out16], 15, [trunc, i8, 1]],
                            [ret, 1]
                        ]
                    ]
                ]
            ],
            ['if', ['or', ['<', slen, 2], ['>', slen, 45]], [ret, 0]],
            [
                'let',
                [[groups, i64, ['ptr->i64', [alloca, 16]]], [ng, i64, 0], [dc_idx, i64, -1], [pos, i64, 0]],
                [memset, ['i64->ptr', groups], 0, 16],
                [
                    'if',
                    ['==', [zext, i64, [load, i8, ['i64->ptr', s_ptr], 0]], 58],
                    [
                        progn,
                        ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', s_ptr], 1]], 58], [ret, 0]],
                        ['set!', dc_idx, 0],
                        ['set!', pos, 2]
                    ]
                ],
                [
                    while,
                    ['<', pos, slen],
                    ['if', ['>=', ng, 8], [ret, 0]],
                    [
                        'let',
                        [[gstart, i64, pos], [gval, i64, 0], [nd, i64, 0]],
                        [
                            while,
                            ['<', pos, slen],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, ['i64->ptr', s_ptr], pos]]], [d, i64, -1]],
                                [
                                    'if',
                                    ['and', ['>=', c, 48], ['<=', c, 57]],
                                    ['set!', d, ['-', c, 48]],
                                    [
                                        'if',
                                        ['and', ['>=', c, 97], ['<=', c, 102]],
                                        ['set!', d, ['-', c, 87]],
                                        ['if', ['and', ['>=', c, 65], ['<=', c, 70]], ['set!', d, ['-', c, 55]]]
                                    ]
                                ],
                                ['if', ['<', d, 0], [break]],
                                ['set!', gval, ['or', [shl, gval, 4], d]],
                                ['set!', nd, ['+', nd, 1]],
                                ['if', ['>', nd, 4], [ret, 0]],
                                ['set!', pos, ['+', pos, 1]]
                            ]
                        ],
                        ['if', ['==', nd, 0], [ret, 0]],
                        [
                            'if',
                            ['and', ['<', pos, slen], ['==', [zext, i64, [load, i8, ['i64->ptr', s_ptr], pos]], 46]],
                            [
                                progn,
                                ['if', ['or', ['and', ['==', ng, 0], ['<', dc_idx, 0]], ['>', ng, 6]], [ret, 0]],
                                [
                                    'let',
                                    [[ip4, i64, [call, "rt_w2p_parse_ipv4", ['+', s_ptr, gstart], ['-', slen, gstart]]]],
                                    ['if', ['<', ip4, 0], [ret, 0]],
                                    [store, i8, ['i64->ptr', groups], ['*', ng, 2], [trunc, i8, ['and', ip4, 255]]],
                                    [store, i8, ['i64->ptr', groups], ['+', ['*', ng, 2], 1], [trunc, i8, ['and', [shr, ip4, 8], 255]]],
                                    [store, i8, ['i64->ptr', groups], ['+', ['*', ng, 2], 2], [trunc, i8, ['and', [shr, ip4, 16], 255]]],
                                    [store, i8, ['i64->ptr', groups], ['+', ['*', ng, 2], 3], [trunc, i8, ['and', [shr, ip4, 24], 255]]],
                                    ['set!', ng, ['+', ng, 2]],
                                    ['set!', pos, slen],
                                    [break]
                                ]
                            ]
                        ],
                        [store, i8, ['i64->ptr', groups], ['*', ng, 2], [trunc, i8, ['and', [shr, gval, 8], 255]]],
                        [store, i8, ['i64->ptr', groups], ['+', ['*', ng, 2], 1], [trunc, i8, ['and', gval, 255]]],
                        ['set!', ng, ['+', ng, 1]],
                        ['if', ['==', pos, slen], [break]],
                        ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', s_ptr], pos]], 58], [ret, 0]],
                        ['set!', pos, ['+', pos, 1]],
                        ['if', ['==', pos, slen], [ret, 0]],
                        [
                            'if',
                            ['==', [zext, i64, [load, i8, ['i64->ptr', s_ptr], pos]], 58],
                            [
                                progn,
                                ['if', ['>=', dc_idx, 0], [ret, 0]],
                                ['set!', dc_idx, ng],
                                ['set!', pos, ['+', pos, 1]],
                                ['if', ['==', pos, slen], [break]]
                            ]
                        ]
                    ]
                ],
                [memset, ['i64->ptr', out16], 0, 16],
                [
                    'if',
                    ['<', dc_idx, 0],
                    [
                        progn,
                        ['if', ['!=', ng, 8], [ret, 0]],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<', i, 16],
                                [store, i8, ['i64->ptr', out16], i, [load, i8, ['i64->ptr', groups], i]],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [ret, 1]
                    ],
                    [
                        progn,
                        ['if', ['>=', ng, 8], [ret, 0]],
                        [
                            'let',
                            [
                                [head_b, i64, ['*', dc_idx, 2]],
                                [zero_b, i64, ['*', ['-', 8, ng], 2]],
                                [tail_b, i64, ['*', ['-', ng, dc_idx], 2]],
                                [i, i64, 0]
                            ],
                            [
                                while,
                                ['<', i, head_b],
                                [store, i8, ['i64->ptr', out16], i, [load, i8, ['i64->ptr', groups], i]],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['set!', i, 0],
                            [
                                while,
                                ['<', i, tail_b],
                                [
                                    store,
                                    i8,
                                    ['i64->ptr', out16],
                                    ['+', ['+', head_b, zero_b], i],
                                    [load, i8, ['i64->ptr', groups], ['+', head_b, i]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [ret, 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_fmt_ipv4",
            [[ip_ptr, i64]],
            '->',
            [val],
            [
                'let',
                [[buf, i64, ['ptr->i64', [alloca, 24]]], [pos, i64, 0], [oct, i64, 0]],
                [
                    while,
                    ['<', oct, 4],
                    [
                        'if',
                        ['>', oct, 0],
                        [progn, [store, i8, ['i64->ptr', buf], pos, [trunc, i8, 46]], ['set!', pos, ['+', pos, 1]]]
                    ],
                    [
                        'let',
                        [[v, i64, [zext, i64, [load, i8, ['i64->ptr', ip_ptr], oct]]]],
                        [
                            'if',
                            ['>=', v, 100],
                            [
                                'let*',
                                [
                                    [d0, i64, [sdiv, v, 100]],
                                    [r0, i64, ['-', v, ['*', d0, 100]]],
                                    [d1, i64, [sdiv, r0, 10]],
                                    [d2, i64, ['-', r0, ['*', d1, 10]]]
                                ],
                                [store, i8, ['i64->ptr', buf], pos, [trunc, i8, ['+', 48, d0]]],
                                [store, i8, ['i64->ptr', buf], ['+', pos, 1], [trunc, i8, ['+', 48, d1]]],
                                [store, i8, ['i64->ptr', buf], ['+', pos, 2], [trunc, i8, ['+', 48, d2]]],
                                ['set!', pos, ['+', pos, 3]]
                            ],
                            [
                                'if',
                                ['>=', v, 10],
                                [
                                    'let*',
                                    [[d1, i64, [sdiv, v, 10]], [d2, i64, ['-', v, ['*', d1, 10]]]],
                                    [store, i8, ['i64->ptr', buf], pos, [trunc, i8, ['+', 48, d1]]],
                                    [store, i8, ['i64->ptr', buf], ['+', pos, 1], [trunc, i8, ['+', 48, d2]]],
                                    ['set!', pos, ['+', pos, 2]]
                                ],
                                [
                                    progn,
                                    [store, i8, ['i64->ptr', buf], pos, [trunc, i8, ['+', 48, v]]],
                                    ['set!', pos, ['+', pos, 1]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', oct, ['+', oct, 1]]
                ],
                [ret, [call, "rt_w1s_str_from_buf", buf, pos]]
            ]
        ],
        [
            routine,
            "rt_acr_fmt_ipv6",
            [[addr16, i64]],
            '->',
            [val],
            [
                'let',
                [
                    [ws, i64, ['ptr->i64', [alloca, 64]]],
                    [buf, i64, ['ptr->i64', [alloca, 48]]],
                    [i, i64, 0],
                    [best_pos, i64, -1],
                    [best_len, i64, 0],
                    [cur_pos, i64, -1],
                    [cur_len, i64, 0]
                ],
                [
                    while,
                    ['<', i, 8],
                    [
                        'let*',
                        [
                            [hi, i64, [zext, i64, [load, i8, ['i64->ptr', addr16], ['*', i, 2]]]],
                            [lo, i64, [zext, i64, [load, i8, ['i64->ptr', addr16], ['+', ['*', i, 2], 1]]]],
                            [w, i64, ['or', [shl, hi, 8], lo]]
                        ],
                        [store, i64, ['i64->ptr', ws], ['*', i, 8], w],
                        [
                            'if',
                            ['==', w, 0],
                            [
                                progn,
                                ['if', ['<', cur_pos, 0], ['set!', cur_pos, i]],
                                ['set!', cur_len, ['+', cur_len, 1]],
                                [
                                    'if',
                                    ['and', ['>=', cur_len, 2], ['>', cur_len, best_len]],
                                    [progn, ['set!', best_pos, cur_pos], ['set!', best_len, cur_len]]
                                ]
                            ],
                            [progn, ['set!', cur_pos, -1], ['set!', cur_len, 0]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    'let',
                    [[pos, i64, 0]],
                    ['set!', i, 0],
                    [
                        while,
                        ['<', i, 8],
                        [
                            'if',
                            ['and', ['>=', best_len, 2], ['==', i, best_pos]],
                            [
                                progn,
                                [store, i8, ['i64->ptr', buf], pos, [trunc, i8, 58]],
                                [store, i8, ['i64->ptr', buf], ['+', pos, 1], [trunc, i8, 58]],
                                ['set!', pos, ['+', pos, 2]],
                                ['set!', i, ['+', i, best_len]],
                                [continue]
                            ]
                        ],
                        [
                            'if',
                            ['and', ['>', i, 0], ['not', ['and', ['>=', best_len, 2], ['==', i, ['+', best_pos, best_len]]]]],
                            [progn, [store, i8, ['i64->ptr', buf], pos, [trunc, i8, 58]], ['set!', pos, ['+', pos, 1]]]
                        ],
                        [
                            'let',
                            [[w, i64, [load, i64, ['i64->ptr', ws], ['*', i, 8]]], [started, i64, 0], [sh, i64, 12]],
                            [
                                while,
                                ['>=', sh, 0],
                                [
                                    'let',
                                    [[nib, i64, ['and', [shr, w, sh], 15]]],
                                    [
                                        'if',
                                        ['or', ['!=', nib, 0], ['!=', started, 0], ['==', sh, 0]],
                                        [
                                            'let',
                                            [[ch, i64, ['if', ['<', nib, 10], ['+', 48, nib], ['+', 87, nib]]]],
                                            [store, i8, ['i64->ptr', buf], pos, [trunc, i8, ch]],
                                            ['set!', pos, ['+', pos, 1]],
                                            ['set!', started, 1]
                                        ]
                                    ]
                                ],
                                ['set!', sh, ['-', sh, 4]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, [call, "rt_w1s_str_from_buf", buf, pos]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp6_listen",
            [[port_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[pw, i64, ['val->i64', port_val]]],
                ['if', ['!=', ['and', pw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [raw_p, i64, [sar, pw, 3]],
                        [loopback, i64, ['if', ['<', raw_p, 0], 0, 1]],
                        [port, i64, ['if', ['<', raw_p, 0], ['-', 0, raw_p], raw_p]]
                    ],
                    ['if', ['or', ['<', port, 0], ['>', port, 65535]], [ret, [nil]]],
                    [
                        'let',
                        [[lfd, i64, [sys, socket, 10, 526337, 0]]],
                        ['if', ['<', lfd, 0], [ret, [nil]]],
                        [
                            'let',
                            [[one_i, i64, ['ptr->i64', [alloca, 8]]], [sa_i, i64, ['ptr->i64', [alloca, 32]]]],
                            [store, i32, ['i64->ptr', one_i], 0, [trunc, i32, 1]],
                            ['sys-void', setsockopt, lfd, 1, 2, one_i, 4],
                            [memset, ['i64->ptr', sa_i], 0, 28],
                            [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 10]],
                            [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                            [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]],
                            ['if', ['!=', loopback, 0], [store, i8, ['i64->ptr', sa_i], 23, [trunc, i8, 1]]],
                            ['if', ['<', [sys, bind, lfd, sa_i, 28], 0], [progn, ['sys-void', close, lfd], [ret, [nil]]]],
                            ['if', ['<', [sys, listen, lfd, 1024], 0], [progn, ['sys-void', close, lfd], [ret, [nil]]]],
                            [tailcall, "rt_acr_tcp_listen_publish", lfd, 28]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_tcp6_connect",
            [[host_str, val], [port_val, val], [timeout_ms_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [
                    [hw, i64, ['val->i64', host_str]],
                    [pw, i64, ['val->i64', port_val]],
                    [tw, i64, ['val->i64', timeout_ms_val]]
                ],
                ['if', ['!=', ['and', hw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['or', ['!=', ['and', pw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [ho, i64, ['-', hw, 2]],
                        [hlen, i64, [load, i64, ['i64->ptr', ho], 8]],
                        [port, i64, [sar, pw, 3]],
                        [tmo_ms, i64, [sar, tw, 3]]
                    ],
                    ['if', ['or', ['<', port, 1], ['>', port, 65535]], [ret, [nil]]],
                    [
                        'let',
                        [[sa_i, i64, ['ptr->i64', [alloca, 32]]]],
                        [memset, ['i64->ptr', sa_i], 0, 28],
                        ['if', ['==', [call, "rt_acr_parse_ipv6", ['+', ho, 16], hlen, ['+', sa_i, 8]], 0], [ret, [nil]]],
                        [
                            'let',
                            [[fd, i64, [sys, socket, 10, 526337, 0]]],
                            ['if', ['<', fd, 0], [ret, [nil]]],
                            [
                                'let',
                                [[one_i, i64, ['ptr->i64', [alloca, 8]]], [deadline, i64, -1]],
                                [store, i32, ['i64->ptr', one_i], 0, [trunc, i32, 1]],
                                ['sys-void', setsockopt, fd, 6, 1, one_i, 4],
                                [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 10]],
                                [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                                [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]],
                                [
                                    'if',
                                    ['>', tmo_ms, 0],
                                    [
                                        'let',
                                        [[now, i64, [call, "rt_w1s_now_ns"]]],
                                        ['if', ['<', now, 0], [progn, ['sys-void', close, fd], [ret, [nil]]]],
                                        [
                                            'let',
                                            [[tc, i64, ['if', ['>', tmo_ms, 86400000], 86400000, tmo_ms]]],
                                            ['set!', deadline, ['+', now, ['*', tc, 1000000]]]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[rc, i64, [sys, connect, fd, sa_i, 28]]],
                                    ['if', ['==', rc, 0], [tailcall, "rt_acr_tcp_fd_publish_stream", fd]],
                                    [
                                        'if',
                                        ['or', ['==', rc, -115], ['==', rc, -114], ['==', rc, -4]],
                                        [
                                            progn,
                                            [
                                                'if',
                                                ['==', [call, "rt_acr_connect_wait", fd, tmo_ms, deadline], 0],
                                                [progn, ['sys-void', close, fd], [ret, [nil]]]
                                            ],
                                            [tailcall, "rt_acr_tcp_fd_publish_stream", fd]
                                        ]
                                    ],
                                    ['sys-void', close, fd],
                                    [ret, [nil]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_bind",
            [[host_str, val], [port_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[hw, i64, ['val->i64', host_str]], [pw, i64, ['val->i64', port_val]]],
                ['if', ['!=', ['and', hw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['if', ['!=', ['and', pw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [[ho, i64, ['-', hw, 2]], [hlen, i64, [load, i64, ['i64->ptr', ho], 8]], [port, i64, [sar, pw, 3]]],
                    ['if', ['or', ['<', port, 0], ['>', port, 65535]], [ret, [nil]]],
                    [
                        'let',
                        [
                            [sa_i, i64, ['ptr->i64', [alloca, 32]]],
                            [sa_out_i, i64, ['ptr->i64', [alloca, 32]]],
                            [alen_i, i64, ['ptr->i64', [alloca, 8]]],
                            [af, i64, 0],
                            [salen, i64, 0]
                        ],
                        [memset, ['i64->ptr', sa_i], 0, 28],
                        [
                            'if',
                            ['==', hlen, 0],
                            [
                                progn,
                                ['set!', af, 2],
                                ['set!', salen, 16],
                                [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 2]],
                                [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                                [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]],
                                [store, i32, ['i64->ptr', sa_i], 4, [trunc, i32, 0]]
                            ],
                            [
                                'let',
                                [[ip4, i64, [call, "rt_w2p_parse_ipv4", ['+', ho, 16], hlen]]],
                                [
                                    'if',
                                    ['>=', ip4, 0],
                                    [
                                        progn,
                                        ['set!', af, 2],
                                        ['set!', salen, 16],
                                        [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 2]],
                                        [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                                        [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]],
                                        [store, i32, ['i64->ptr', sa_i], 4, [trunc, i32, ip4]]
                                    ],
                                    [
                                        'if',
                                        ['!=', [call, "rt_acr_parse_ipv6", ['+', ho, 16], hlen, ['+', sa_i, 8]], 0],
                                        [
                                            progn,
                                            ['set!', af, 10],
                                            ['set!', salen, 28],
                                            [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 10]],
                                            [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                                            [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]]
                                        ],
                                        [ret, [nil]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[fd, i64, [sys, socket, af, 526338, 0]]],
                            ['if', ['<', fd, 0], [ret, [nil]]],
                            ['if', ['<', [sys, bind, fd, sa_i, salen], 0], [progn, ['sys-void', close, fd], [ret, [nil]]]],
                            [memset, ['i64->ptr', sa_out_i], 0, 28],
                            [store, i32, ['i64->ptr', alen_i], 0, [trunc, i32, 28]],
                            [
                                'if',
                                ['<', [call, "rt_acr_sys_getsockname", fd, sa_out_i, alen_i], 0],
                                [progn, ['sys-void', close, fd], [ret, [nil]]]
                            ],
                            [
                                'let*',
                                [
                                    [hi, i64, [zext, i64, [load, i8, ['i64->ptr', sa_out_i], 2]]],
                                    [lo, i64, [zext, i64, [load, i8, ['i64->ptr', sa_out_i], 3]]],
                                    [bport, i64, ['or', [shl, hi, 8], lo]],
                                    [pub, val, [call, "rt_acr_tcp_fd_publish_kind", fd, 2]]
                                ],
                                ['if', ['==', ['val->i64', pub], 7], [ret, [nil]]],
                                [tailcall, "rt_b_cons", pub, ['fix-word', [shl, bport, 3]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_send_to",
            [[fd_val, val], [host_str, val], [port_val, val], [data_str, val], [timeout_ms_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [
                    [fw, i64, ['val->i64', fd_val]],
                    [hw, i64, ['val->i64', host_str]],
                    [pw, i64, ['val->i64', port_val]],
                    [dw, i64, ['val->i64', data_str]],
                    [tw, i64, ['val->i64', timeout_ms_val]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', fw, 7], 0], ['!=', ['and', pw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', hw, 7], 2], ['!=', ['and', dw, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [ho, i64, ['-', hw, 2]],
                        [hlen, i64, [load, i64, ['i64->ptr', ho], 8]],
                        [port, i64, [sar, pw, 3]],
                        [tmo_ms, i64, [sar, tw, 3]]
                    ],
                    ['if', ['or', ['<', port, 1], ['>', port, 65535]], [ret, [nil]]],
                    [
                        'let',
                        [[sa_i, i64, ['ptr->i64', [alloca, 32]]], [salen, i64, 0]],
                        [memset, ['i64->ptr', sa_i], 0, 28],
                        [
                            'let',
                            [[ip4, i64, [call, "rt_w2p_parse_ipv4", ['+', ho, 16], hlen]]],
                            [
                                'if',
                                ['>=', ip4, 0],
                                [
                                    progn,
                                    ['set!', salen, 16],
                                    [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 2]],
                                    [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                                    [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]],
                                    [store, i32, ['i64->ptr', sa_i], 4, [trunc, i32, ip4]]
                                ],
                                [
                                    'if',
                                    ['!=', [call, "rt_acr_parse_ipv6", ['+', ho, 16], hlen, ['+', sa_i, 8]], 0],
                                    [
                                        progn,
                                        ['set!', salen, 28],
                                        [store, i16, ['i64->ptr', sa_i], 0, [trunc, i16, 10]],
                                        [store, i8, ['i64->ptr', sa_i], 2, [trunc, i8, ['and', [shr, port, 8], 255]]],
                                        [store, i8, ['i64->ptr', sa_i], 3, [trunc, i8, ['and', port, 255]]]
                                    ],
                                    [ret, [nil]]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [th, i64, [sar, fw, 3]],
                                [fd, i64, [call, "rt_acr_tcp_fd_get", th]],
                                [deadline, i64, -1],
                                [rc, i64, -1]
                            ],
                            ['if', ['<', fd, 0], [ret, [nil]]],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let*',
                                    [[doff, i64, ['-', ['val->i64', data_str], 2]], [slen, i64, [load, i64, ['i64->ptr', doff], 8]]],
                                    ['set!', rc, [sys, sendto, fd, ['+', doff, 16], slen, 16448, sa_i, salen]]
                                ],
                                ['if', ['==', rc, -4], [continue]],
                                ['if', ['!=', rc, -11], [break]],
                                ['if', ['==', tmo_ms, 0], [break]],
                                [
                                    'let',
                                    [[wdl, i64, -1]],
                                    [
                                        'if',
                                        ['>', tmo_ms, 0],
                                        [
                                            'let-mv',
                                            [[d2, i64], [w2, i64]],
                                            [call, "rt_acr_net_wait_dl", deadline, tmo_ms],
                                            ['set!', deadline, d2],
                                            ['set!', wdl, w2]
                                        ]
                                    ],
                                    ['if', ['and', ['>', tmo_ms, 0], ['<', wdl, 0]], [break]],
                                    ['if', ['<=', [call, "rt_acr_reactor_wait_fd_dl", fd, 4, wdl, ['+', th, 1]], 0], [break]]
                                ]
                            ],
                            ['call-void', "rt_acr_tcp_fd_put", th],
                            [ret, ['if', ['<', rc, 0], [nil], ['fix-word', [shl, rc, 3]]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_recv_from",
            [[fd_val, val], [max_bytes_val, val], [timeout_ms_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [
                    [fw, i64, ['val->i64', fd_val]],
                    [mw, i64, ['val->i64', max_bytes_val]],
                    [tw, i64, ['val->i64', timeout_ms_val]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', fw, 7], 0], ['!=', ['and', mw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[max_b, i64, [sar, mw, 3]], [tmo_ms, i64, [sar, tw, 3]]],
                    ['if', ['or', ['<', max_b, 0], ['>', max_b, 16777216]], [ret, [nil]]],
                    [
                        'let*',
                        [[th, i64, [sar, fw, 3]], [fd, i64, [call, "rt_acr_tcp_fd_get", th]]],
                        ['if', ['<', fd, 0], [ret, [nil]]],
                        [
                            'let',
                            [
                                [sbuf, i64, ['ptr->i64', [alloca, 4096]]],
                                [sa_i, i64, ['ptr->i64', [alloca, 128]]],
                                [alen_i, i64, ['ptr->i64', [alloca, 8]]],
                                [buf, i64, 0],
                                [mcap, i64, 0],
                                [deadline, i64, -1],
                                [rc, i64, -1]
                            ],
                            [
                                'if',
                                ['<=', max_b, 4096],
                                ['set!', buf, sbuf],
                                [
                                    'let*',
                                    [[cap, i64, ['and', ['+', max_b, 4095], -4096]], [m, i64, [sys, mmap, 0, cap, 3, 34, -1, 0]]],
                                    [
                                        'if',
                                        ['or', ['<=', m, 0], ['u>', m, -4096]],
                                        [progn, ['call-void', "rt_acr_tcp_fd_put", th], [ret, [nil]]]
                                    ],
                                    ['set!', buf, m],
                                    ['set!', mcap, cap]
                                ]
                            ],
                            [
                                while,
                                ['==', 1, 1],
                                [memset, ['i64->ptr', sa_i], 0, 128],
                                [store, i32, ['i64->ptr', alen_i], 0, [trunc, i32, 128]],
                                ['set!', rc, [sys, recvfrom, fd, buf, max_b, 64, sa_i, alen_i]],
                                ['if', ['==', rc, -4], [continue]],
                                ['if', ['!=', rc, -11], [break]],
                                ['if', ['==', tmo_ms, 0], [break]],
                                [
                                    'let',
                                    [[wdl, i64, -1]],
                                    [
                                        'if',
                                        ['>', tmo_ms, 0],
                                        [
                                            'let-mv',
                                            [[d2, i64], [w2, i64]],
                                            [call, "rt_acr_net_wait_dl", deadline, tmo_ms],
                                            ['set!', deadline, d2],
                                            ['set!', wdl, w2]
                                        ]
                                    ],
                                    ['if', ['and', ['>', tmo_ms, 0], ['<', wdl, 0]], [break]],
                                    ['if', ['<=', [call, "rt_acr_reactor_wait_fd_dl", fd, 1, wdl, ['+', th, 1]], 0], [break]]
                                ]
                            ],
                            ['call-void', "rt_acr_tcp_fd_put", th],
                            ['if', ['<', rc, 0], [progn, ['if', ['>', mcap, 0], ['sys-void', munmap, buf, mcap]], [ret, [nil]]]],
                            [
                                'let',
                                [
                                    [
                                        payload,
                                        val,
                                        ['if', ['==', rc, 0], [data, "acr_d_reactor_empty"], [call, "rt_w1s_str_from_buf", buf, rc]]
                                    ]
                                ],
                                ['if', ['>', mcap, 0], ['sys-void', munmap, buf, mcap]],
                                [
                                    'let*',
                                    [
                                        [fam, i64, ['and', [zext, i64, [load, i16, ['i64->ptr', sa_i], 0]], 65535]],
                                        [phi, i64, [zext, i64, [load, i8, ['i64->ptr', sa_i], 2]]],
                                        [plo, i64, [zext, i64, [load, i8, ['i64->ptr', sa_i], 3]]],
                                        [pport, i64, ['or', [shl, phi, 8], plo]],
                                        [
                                            peer_ip,
                                            val,
                                            [
                                                'if',
                                                ['==', fam, 2],
                                                [call, "rt_acr_fmt_ipv4", ['+', sa_i, 4]],
                                                ['if', ['==', fam, 10], [call, "rt_acr_fmt_ipv6", ['+', sa_i, 8]], [data, "acr_d_reactor_empty"]]
                                            ]
                                        ],
                                        [l2, val, [call, "rt_b_cons", ['fix-word', [shl, pport, 3]], [nil]]],
                                        [l1, val, [call, "rt_b_cons", peer_ip, l2]]
                                    ],
                                    [tailcall, "rt_b_cons", payload, l1]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [routine, "rt_acr_udp_close", [[fd_val, val]], '->', [val], [tailcall, "rt_acr_tcp_close", fd_val]]
    ].

%% Return additional static .data forms for distributed node diagnostics and ALNODE02 handshake labels.
% local
xa_acr_reactor_node_data_forms() ->
    [
        [
            data,
            "acr_d_node_msg_cookie",
            "string",
            "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"
        ],
        [data, "acr_d_node_msg_net_err", "string", "ACR node network error\n"],
        [
            data,
            "acr_d_node_msg_no_peer",
            "string",
            "send: no node-connect connection to the destination node\n"
        ],
        [
            data,
            "acr_d_node_msg_send_err",
            "string",
            "send: remote node connection failed or stayed full for 1 s (dropped; node-connect again)\n"
        ],
        [
            data,
            "acr_d_node_msg_bind_err",
            "string",
            "node-listen: cannot bind or listen on the node port (address already in use?)\n"
        ],
        [
            data,
            "acr_d_node_msg_host",
            "string",
            "node-connect: host must be a dotted-quad IPv4 address or localhost\n"
        ],
        [
            data,
            "acr_d_node_msg_auth",
            "string",
            "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, or not an Alien node)\n"
        ],
        [
            data,
            "acr_d_node_msg_nc_cap",
            "string",
            "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"
        ],
        [
            data,
            "acr_d_node_msg_nc_to",
            "string",
            "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"
        ],
        [
            data,
            "acr_d_node_msg_nc_sh",
            "string",
            "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"
        ],
        [
            data,
            "acr_d_node_msg_nc_rst",
            "string",
            "node-connect: network error during the handshake (connection reset)\n"
        ],
        [
            data,
            "acr_d_node_msg_nc_conn",
            "string",
            "node-connect: cannot reach the listener (connection refused, unreachable, or 10 s connect timeout)\n"
        ],
        [data, "acr_d_node_msg_clone_err", "string", "ACR node thread creation error\n"],
        [
            data,
            "acr_d_node_msg_relisten",
            "string",
            "node-listen: this node is already listening (a repeat call needs the same node-id and port 0 or the bound port)\n"
        ],
        [
            data,
            "acr_d_node_msg_id0",
            "string",
            "node-listen/node-connect: node ids 0 (the local alias of pids minted before node-listen) and 4294967295 (unroutable remote pids) are reserved; use 1..4294967294\n"
        ],
        [data, "acr_d_node_magic", "raw", [65, 76, 78, 79, 68, 69, 48, 50]],
        [data, "acr_d_node_lbl_c", "raw", [65, 76, 78, 79, 68, 69, 45, 67]],
        [data, "acr_d_node_lbl_s", "raw", [65, 76, 78, 79, 68, 69, 45, 83]]
    ].

%% Return Alien-S v2 routines for ACR distributed node-listen, node-connect and remote send primitives.
% local
xa_acr_reactor_node_routines() ->
    [
        [
            routine,
            "rt_acr_node_backoff",
            [[wake_ns, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [act, i64, [load, i64, ['i64->ptr', ['+', tc, 122888]], 0]]],
                [
                    'if',
                    ['==', act, 0],
                    [
                        'let',
                        [[ts, ptr, [alloca, 16]]],
                        [store, i64, ts, 0, 0],
                        [store, i64, ts, 8, 50000],
                        ['sys-void', nanosleep, ['ptr->i64', ts], 0],
                        [ret]
                    ]
                ],
                [
                    'let*',
                    [
                        [w, i64, [load, i64, ['i64->ptr', ['+', tc, 122896]], 0]],
                        [sched_rsp, i64, [load, i64, ['i64->ptr', w], 40]],
                        [sched_tc, i64, [load, i64, ['i64->ptr', w], 48]]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc, 122928]], 0, 2],
                    [store, i64, ['i64->ptr', ['+', tc, 122936]], 0, wake_ns],
                    ['call-void', "rt_acr_ctx_switch", ['+', act, 24], sched_rsp, sched_tc],
                    ['call-void', "rt_acr_finish_handoff"]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_node_lock_peer",
            [[peer, i64], [dl_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[lk, i64, ['+', peer, 16]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', lk], 0], 0],
                        ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ['i64->ptr', lk], 0, 0, 1], ['if', ok, [ret, 0]]]
                    ],
                    [
                        'let',
                        [[now, i64, [call, "rt_w1s_now_ns"]]],
                        ['if', ['or', ['<', now, 0], ['>=', now, dl_ns]], [ret, -1]],
                        ['call-void', "rt_acr_node_backoff", ['+', now, 50000]]
                    ]
                ],
                [ret, -1]
            ]
        ],
        [
            routine,
            "rt_acr_node_wait_dl",
            [[fd, i64], [events, i64], [dl_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[now, i64, [call, "rt_w1s_now_ns"]]],
                ['if', ['or', ['<', now, 0], ['>=', now, dl_ns]], [ret, 0]],
                [
                    'let',
                    [[wms, i64, [sdiv, ['+', ['-', dl_ns, now], 999999], 1000000]]],
                    [tailcall, "rt_acr_reactor_wait_fd", fd, events, ['if', ['<', wms, 1], 1, wms]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_node_xfer",
            [[fd, i64], [buf, i64], [n, i64], [is_write, i64], [dl_ns, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [[off, i64, 0], [rc, i64, 0]],
                [
                    while,
                    ['<', off, n],
                    [
                        'if',
                        ['!=', is_write, 0],
                        ['set!', rc, [sys, sendto, fd, ['+', buf, off], ['-', n, off], 16448, 0, 0]],
                        ['set!', rc, [sys, recvfrom, fd, ['+', buf, off], ['-', n, off], 64, 0, 0]]
                    ],
                    [
                        'if',
                        ['>', rc, 0],
                        ['set!', off, ['+', off, rc]],
                        [
                            'if',
                            ['!=', rc, -4],
                            [
                                progn,
                                ['if', ['==', rc, 0], [ret, off, 0]],
                                ['if', ['!=', rc, -11], [ret, off, rc]],
                                [
                                    'let',
                                    [[wr, i64, [call, "rt_acr_node_wait_dl", fd, ['if', ['!=', is_write, 0], 4, 1], dl_ns]]],
                                    ['if', ['==', wr, 0], [ret, off, -11]],
                                    ['if', ['<', wr, 0], [ret, off, wr]]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, off, 1]
            ]
        ],
        [
            routine,
            "rt_acr_node_client_hs",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[ck_p, i64], [ck_l, i64]],
                [call, "rt_w2p_cookie_get"],
                ['if', ['==', ck_p, 0], [ret, 0]]
            ],
            [
                'let*',
                [
                    [sbuf, i64, ['ptr->i64', [alloca, 40]]],
                    [ns_p, i64, ['+', sbuf, 8]],
                    [cbuf, i64, ['ptr->i64', [alloca, 64]]],
                    [cmac_p, i64, ['+', cbuf, 32]],
                    [smac_rx, i64, ['ptr->i64', [alloca, 32]]],
                    [smac_exp, i64, ['ptr->i64', [alloca, 32]]],
                    [now1, i64, [call, "rt_w1s_now_ns"]]
                ],
                ['if', ['<', now1, 0], [ret, 5]],
                [
                    'let-mv',
                    [[g1, i64], [s1, i64]],
                    [call, "rt_acr_node_xfer", fd, sbuf, 40, 0, ['+', now1, 5000000000]],
                    [
                        'if',
                        ['!=', s1, 1],
                        [
                            progn,
                            ['if', ['>', g1, 0], [ret, 4]],
                            ['if', ['==', s1, 0], [ret, 2]],
                            ['if', ['==', s1, -11], [ret, 3]],
                            [ret, 5]
                        ]
                    ]
                ],
                [
                    'if',
                    [
                        '!=',
                        [load, i64, ['i64->ptr', sbuf], 0],
                        [load, i64, ['i64->ptr', ['val->i64', [data, "acr_d_node_magic"]]], 0]
                    ],
                    [ret, 0]
                ],
                ['if', ['!=', [sys, getrandom, cbuf, 32, 0], 32], [ret, 0]],
                [
                    'if',
                    ['==', [call, "rt_w2p_mac", ['val->i64', [data, "acr_d_node_lbl_c"]], ns_p, cbuf, cmac_p], 0],
                    [ret, 0]
                ],
                [
                    'let',
                    [[now2, i64, [call, "rt_w1s_now_ns"]]],
                    ['if', ['<', now2, 0], [ret, 5]],
                    [
                        'let-mv',
                        [[g2, i64], [s2, i64]],
                        [call, "rt_acr_node_xfer", fd, cbuf, 64, 1, ['+', now2, 5000000000]],
                        ['if', ['!=', s2, 1], [ret, 5]]
                    ]
                ],
                [
                    'let',
                    [[now3, i64, [call, "rt_w1s_now_ns"]]],
                    ['if', ['<', now3, 0], [ret, 5]],
                    [
                        'let-mv',
                        [[g3, i64], [s3, i64]],
                        [call, "rt_acr_node_xfer", fd, smac_rx, 32, 0, ['+', now3, 5000000000]],
                        ['if', ['!=', s3, 1], [ret, ['if', ['>', g3, 0], 2, 0]]]
                    ]
                ],
                [
                    'if',
                    ['==', [call, "rt_w2p_mac", ['val->i64', [data, "acr_d_node_lbl_s"]], cbuf, ns_p, smac_exp], 0],
                    [ret, 0]
                ],
                ['if', ['==', [call, "rt_w2p_ct_eq", smac_exp, smac_rx, 32], 0], [ret, 0]],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_node_dial",
            [[fd, i64], [ip, i64], [pi, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[one, ptr, [alloca, 8]], [sa, ptr, [alloca, 16]]],
                [store, i32, one, 0, [trunc, i32, 1]],
                ['sys-void', setsockopt, fd, 6, 1, ['ptr->i64', one], 4],
                [memset, sa, [trunc, i8, 0], 16],
                [store, i16, sa, 0, [trunc, i16, 2]],
                [store, i8, sa, 2, [trunc, i8, [shr, pi, 8]]],
                [store, i8, sa, 3, [trunc, i8, pi]],
                [store, i32, sa, 4, [trunc, i32, ip]],
                [
                    'let',
                    [[rc, i64, [sys, connect, fd, ['ptr->i64', sa], 16]]],
                    [
                        'if',
                        ['!=', rc, 0],
                        [
                            progn,
                            ['if', ['and', ['!=', rc, -115], ['!=', rc, -114], ['!=', rc, -4]], [ret, 6]],
                            [
                                'let',
                                [[now, i64, [call, "rt_w1s_now_ns"]]],
                                ['if', ['<', now, 0], [ret, 6]],
                                ['if', ['==', [call, "rt_acr_connect_wait", fd, 10000, ['+', now, 10000000000]], 0], [ret, 6]]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_acr_node_client_hs", fd]
            ]
        ],
        [
            routine,
            "rt_acr_node_peer_get",
            [[ni, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [plk, i64, ['sym-addr', "rt_peer_lock"]],
                    [bkt, i64, ['and', ni, 255]],
                    [bkts_i, i64, ['sym-addr', "rt_peer_buckets"]],
                    [peer, i64, 0]
                ],
                ['call-void', "rt_spin_lock", plk],
                ['call-void', "rt_w2p_tc_lock_set", 64],
                [
                    'let',
                    [[cur, i64, [loadx, i64, ['i64->ptr', bkts_i], bkt, 8, 0]]],
                    [
                        while,
                        ['!=', cur, 0],
                        ['if', ['==', [load, i64, ['i64->ptr', cur], 0], ni], [break]],
                        ['set!', cur, [load, i64, ['i64->ptr', cur], 24]]
                    ],
                    [
                        'if',
                        ['!=', cur, 0],
                        ['set!', peer, cur],
                        [
                            'let',
                            [[new_p, i64, [call, "rt_perm_alloc_try", 48]]],
                            [
                                'if',
                                ['!=', new_p, 0],
                                [
                                    'let',
                                    [[np, ptr, ['i64->ptr', new_p]]],
                                    [store, i64, np, 0, ni],
                                    ['store-rel', i64, np, 8, -1],
                                    [store, i64, np, 16, 0],
                                    [store, i64, np, 24, [loadx, i64, ['i64->ptr', bkts_i], bkt, 8, 0]],
                                    ['store-rel', i64, np, 32, 0],
                                    [store, i64, np, 40, 0],
                                    [storex, i64, ['i64->ptr', bkts_i], bkt, 8, 0, new_p],
                                    ['set!', peer, new_p]
                                ]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_w2p_tc_lock_clr", 64],
                ['call-void', "rt_spin_unlock", plk],
                [ret, peer]
            ]
        ],
        [
            routine,
            "rt_acr_node_drop_fd_locked",
            [[peer, i64], [fd, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['store-rel', i64, ['i64->ptr', peer], 8, -1],
            ['call-void', "rt_acr_reactor_del_fd", fd, 0],
            ['sys-void', shutdown, fd, 2]
        ],
        [
            routine,
            "rt_acr_node_write_frame",
            [[peer, i64], [hdr, i64], [enc, i64], [plen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [mh, i64, ['ptr->i64', [alloca, 56]]],
                    [iov, i64, ['ptr->i64', [alloca, 32]]],
                    [lk, i64, ['+', peer, 16]],
                    [total, i64, ['+', plen, 12]],
                    [dl, i64, 0],
                    [off, i64, 0],
                    [got, i64, 0],
                    [fd, i64, -1]
                ],
                [memset, ['i64->ptr', mh], [trunc, i8, 0], 56],
                [store, i64, ['i64->ptr', mh], 16, iov],
                [
                    while,
                    ['==', got, 0],
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', lk], 0], 0],
                        [
                            'let-mv',
                            [[old, i64], [ok, b1]],
                            [cas, i64, ['i64->ptr', lk], 0, 0, 1],
                            ['if', ok, ['set!', got, 1]]
                        ]
                    ],
                    [
                        'if',
                        ['==', got, 0],
                        [
                            'let',
                            [[now, i64, [call, "rt_w1s_now_ns"]]],
                            ['if', ['<', now, 0], [ret, 1]],
                            ['if', ['==', dl, 0], ['set!', dl, ['+', now, 999999999]]],
                            ['if', ['>=', now, dl], [ret, 1]],
                            ['call-void', "rt_acr_node_backoff", ['+', now, 50000]]
                        ]
                    ]
                ],
                ['set!', fd, ['load-acq', i64, ['i64->ptr', peer], 8]],
                ['if', ['<', fd, 0], [progn, ['call-void', "rt_spin_unlock", lk], [ret, 1]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'if',
                        ['<', off, 12],
                        [
                            progn,
                            [store, i64, ['i64->ptr', iov], 0, ['+', hdr, off]],
                            [store, i64, ['i64->ptr', iov], 8, ['-', 12, off]],
                            [store, i64, ['i64->ptr', iov], 16, ['+', enc, 24]],
                            [store, i64, ['i64->ptr', iov], 24, plen],
                            [store, i64, ['i64->ptr', mh], 24, ['if', ['>', plen, 0], 2, 1]]
                        ],
                        [
                            progn,
                            [store, i64, ['i64->ptr', iov], 0, ['+', ['+', enc, 12], off]],
                            [store, i64, ['i64->ptr', iov], 8, ['-', total, off]],
                            [store, i64, ['i64->ptr', mh], 24, 1]
                        ]
                    ],
                    [
                        'let',
                        [[rc, i64, [call, "rt_acr_sys_sendmsg", fd, mh, 16448]]],
                        [
                            'if',
                            ['>', rc, 0],
                            [
                                progn,
                                ['set!', off, ['+', off, rc]],
                                ['if', ['>=', off, total], [progn, ['call-void', "rt_spin_unlock", lk], [ret, 0]]]
                            ],
                            [
                                'if',
                                ['!=', rc, -4],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', rc, -11],
                                        [
                                            progn,
                                            [
                                                'if',
                                                ['==', dl, 0],
                                                [
                                                    'let',
                                                    [[now0, i64, [call, "rt_w1s_now_ns"]]],
                                                    ['set!', dl, ['if', ['<', now0, 0], 1, ['+', now0, 999999999]]]
                                                ]
                                            ],
                                            ['if', ['>', [call, "rt_acr_node_wait_dl", fd, 4, dl], 0], [continue]]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [
                                            [pnid, i64, [load, i64, ['i64->ptr', peer], 0]],
                                            [cgen, i64, ['load-acq', i64, ['i64->ptr', peer], 32]]
                                        ],
                                        ['call-void', "rt_acr_node_drop_fd_locked", peer, fd],
                                        ['call-void', "rt_spin_unlock", lk],
                                        ['call-void', "rt_acr_rmon_flush_node_gen", pnid, cgen],
                                        [ret, 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_node_send_remote",
            [[raw_pid, i64], [dst_node, i64], [msg, val]],
            '->',
            [val],
            [
                'let',
                [[peer, i64, [call, "rt_w2p_peer_lookup", dst_node]]],
                [
                    'if',
                    ['==', peer, 0],
                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_no_peer"]], [ret, [nil]]]
                ],
                ['call-void', "rt_acr_reactor_ensure"],
                [
                    'let*',
                    [
                        [enc, i64, [call, "rt_wire_encode", msg, 1]],
                        [plen, i64, ['and', [load, i64, ['i64->ptr', enc], 16], 4294967295]],
                        [hdr, i64, ['ptr->i64', [alloca, 16]]]
                    ],
                    [store, i32, ['i64->ptr', hdr], 0, [trunc, i32, plen]],
                    [store, i64, ['i64->ptr', hdr], 4, raw_pid],
                    [
                        'let',
                        [[st, i64, [call, "rt_acr_node_write_frame", peer, hdr, enc, plen]]],
                        ['call-void', "rt_w2p_msg_free", enc],
                        [
                            'if',
                            ['!=', st, 0],
                            [progn, ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_send_err"]], [ret, [nil]]]
                        ],
                        [ret, msg]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_node_send_mon_req",
            [[raw_pid, i64], [dst_node, i64], [peer, i64], [my_node, i64], [my_lid, i64], [ref, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[now0, i64, [call, "rt_w1s_now_ns"]]],
                ['if', ['<', now0, 0], [ret, 0]],
                [
                    'let',
                    [[dl, i64, ['+', now0, 999999999]], [lk, i64, ['+', peer, 16]]],
                    ['if', ['!=', [call, "rt_acr_node_lock_peer", peer, dl], 0], [ret, 0]],
                    [
                        'let',
                        [
                            [fd, i64, ['load-acq', i64, ['i64->ptr', peer], 8]],
                            [cgen, i64, ['load-acq', i64, ['i64->ptr', peer], 32]]
                        ],
                        [
                            'if',
                            ['or', ['<', fd, 0], ['<=', cgen, 0]],
                            [progn, ['call-void', "rt_spin_unlock", lk], [ret, 0]]
                        ],
                        [
                            'if',
                            ['==', [call, "rt_acr_rmon_add", ref, my_node, my_lid, raw_pid, dst_node, cgen], 0],
                            [progn, ['call-void', "rt_spin_unlock", lk], [ret, -1]]
                        ],
                        [
                            'let',
                            [
                                [cbuf, i64, ['ptr->i64', [alloca, 48]]],
                                [mh, i64, ['ptr->i64', [alloca, 56]]],
                                [iov, i64, ['ptr->i64', [alloca, 16]]],
                                [off, i64, 0]
                            ],
                            [store, i32, ['i64->ptr', cbuf], 0, [trunc, i32, 2147483649]],
                            [store, i64, ['i64->ptr', cbuf], 4, raw_pid],
                            [store, i64, ['i64->ptr', cbuf], 12, my_node],
                            [store, i64, ['i64->ptr', cbuf], 20, my_lid],
                            [store, i64, ['i64->ptr', cbuf], 28, ref],
                            [store, i64, ['i64->ptr', cbuf], 36, 0],
                            [memset, ['i64->ptr', mh], [trunc, i8, 0], 56],
                            [store, i64, ['i64->ptr', mh], 16, iov],
                            [store, i64, ['i64->ptr', mh], 24, 1],
                            [
                                while,
                                ['<', off, 44],
                                [store, i64, ['i64->ptr', iov], 0, ['+', cbuf, off]],
                                [store, i64, ['i64->ptr', iov], 8, ['-', 44, off]],
                                [
                                    'let',
                                    [[rc, i64, [call, "rt_acr_sys_sendmsg", fd, mh, 16448]]],
                                    [
                                        'if',
                                        ['>', rc, 0],
                                        ['set!', off, ['+', off, rc]],
                                        [
                                            'if',
                                            ['!=', rc, -4],
                                            [
                                                progn,
                                                ['if', ['==', rc, -11], ['if', ['>', [call, "rt_acr_node_wait_dl", fd, 4, dl], 0], [continue]]],
                                                ['call-void', "rt_acr_node_drop_fd_locked", peer, fd],
                                                ['call-void', "rt_spin_unlock", lk],
                                                ['call-void', "rt_acr_rmon_flush_node_gen", dst_node, cgen],
                                                [ret, 2]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_spin_unlock", lk],
                            [ret, 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_node_read_exact_dl",
            [[fd, i64], [buf, i64], [n, i64], [timeout_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[now0, i64, [call, "rt_w1s_now_ns"]]],
                ['if', ['<', now0, 0], [ret, 0]],
                [
                    'let',
                    [
                        [dl, i64, ['+', now0, timeout_ns]],
                        [off, i64, 0],
                        [pfd_i, i64, ['ptr->i64', [alloca, 8]]],
                        [ts_i, i64, ['ptr->i64', [alloca, 16]]]
                    ],
                    [
                        while,
                        ['<', off, n],
                        [
                            'let',
                            [[rc, i64, [sys, recvfrom, fd, ['+', buf, off], ['-', n, off], 64, 0, 0]]],
                            [
                                'if',
                                ['>', rc, 0],
                                ['set!', off, ['+', off, rc]],
                                [
                                    'if',
                                    ['!=', rc, -4],
                                    [
                                        progn,
                                        ['if', ['or', ['==', rc, 0], ['!=', rc, -11]], [ret, 0]],
                                        [
                                            'let',
                                            [[now, i64, [call, "rt_w1s_now_ns"]]],
                                            ['if', ['or', ['<', now, 0], ['>=', now, dl]], [ret, 0]],
                                            [
                                                'let',
                                                [['rem', i64, ['-', dl, now]]],
                                                [store, i64, ['i64->ptr', ts_i], 0, [udiv, 'rem', 1000000000]],
                                                [store, i64, ['i64->ptr', ts_i], 8, [urem, 'rem', 1000000000]],
                                                [store, i32, ['i64->ptr', pfd_i], 0, [trunc, i32, fd]],
                                                [store, i16, ['i64->ptr', pfd_i], 4, [trunc, i16, 1]],
                                                [store, i16, ['i64->ptr', pfd_i], 6, [trunc, i16, 0]],
                                                [
                                                    'let',
                                                    [[prc, i64, [sys, ppoll, pfd_i, 1, ts_i, 0, 8]]],
                                                    ['if', ['==', prc, -4], [continue]],
                                                    ['if', ['<=', prc, 0], [ret, 0]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_ctrl_write_exact",
            [[fd, i64], [buf, i64], [n, i64], [dl_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[off, i64, 0], [pfd_i, i64, ['ptr->i64', [alloca, 8]]], [ts_i, i64, ['ptr->i64', [alloca, 16]]]],
                [
                    while,
                    ['<', off, n],
                    [
                        'let',
                        [[rc, i64, [sys, sendto, fd, ['+', buf, off], ['-', n, off], 16448, 0, 0]]],
                        [
                            'if',
                            ['>', rc, 0],
                            ['set!', off, ['+', off, rc]],
                            [
                                'if',
                                ['!=', rc, -4],
                                [
                                    progn,
                                    ['if', ['!=', rc, -11], [ret, -1]],
                                    [
                                        'let',
                                        [[now, i64, [call, "rt_w1s_now_ns"]]],
                                        ['if', ['or', ['<', now, 0], ['>=', now, dl_ns]], [ret, ['if', ['>', off, 0], -1, 0]]],
                                        [
                                            'let',
                                            [['rem', i64, ['-', dl_ns, now]]],
                                            [store, i64, ['i64->ptr', ts_i], 0, [udiv, 'rem', 1000000000]],
                                            [store, i64, ['i64->ptr', ts_i], 8, [urem, 'rem', 1000000000]],
                                            [store, i32, ['i64->ptr', pfd_i], 0, [trunc, i32, fd]],
                                            [store, i16, ['i64->ptr', pfd_i], 4, [trunc, i16, 4]],
                                            [store, i16, ['i64->ptr', pfd_i], 6, [trunc, i16, 0]],
                                            [
                                                'let',
                                                [[prc, i64, [sys, ppoll, pfd_i, 1, ts_i, 0, 8]]],
                                                ['if', ['==', prc, -4], [continue]],
                                                ['if', ['==', prc, 0], [ret, ['if', ['>', off, 0], -1, 0]]],
                                                ['if', ['<', prc, 0], [ret, -1]],
                                                [
                                                    'let',
                                                    [[rev, i64, ['and', [zext, i64, [load, i16, ['i64->ptr', pfd_i], 6]], 65535]]],
                                                    ['if', ['!=', ['and', rev, 56], 0], [ret, -1]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_ctrl_alloc",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "acr_ctrl_fl_lock"]],
                    [fl, i64, ['sym-addr', "acr_ctrl_fl_head"]],
                    [n, i64, 0]
                ],
                ['call-void', "rt_spin_lock", lk],
                ['set!', n, [load, i64, ['i64->ptr', fl], 0]],
                ['if', ['!=', n, 0], [store, i64, ['i64->ptr', fl], 0, [load, i64, ['i64->ptr', n], 0]]],
                ['call-void', "rt_spin_unlock", lk],
                ['if', ['==', n, 0], ['set!', n, [call, "rt_perm_alloc_try", 64]]],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_acr_ctrl_free",
            [[job, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', job, 0], [ret]],
            [
                'let',
                [[lk, i64, ['sym-addr', "acr_ctrl_fl_lock"]], [fl, i64, ['sym-addr', "acr_ctrl_fl_head"]]],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', job], 0, [load, i64, ['i64->ptr', fl], 0]],
                [store, i64, ['i64->ptr', fl], 0, job],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ],
        [
            routine,
            "rt_acr_ctrl_worker_entry",
            [[unused, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [qlk, i64, ['sym-addr', "acr_ctrl_q_lock"]],
                    [qhd, i64, ['sym-addr', "acr_ctrl_q_head"]],
                    [qtl, i64, ['sym-addr', "acr_ctrl_q_tail"]],
                    [qft, i64, ['sym-addr', "acr_ctrl_q_futex"]],
                    [qln, i64, ['sym-addr', "acr_ctrl_q_len"]],
                    [fbuf, i64, ['ptr->i64', [alloca, 48]]]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[job, i64, 0], [seq, i64, 0]],
                        ['call-void', "rt_spin_lock", qlk],
                        ['set!', job, [load, i64, ['i64->ptr', qhd], 0]],
                        [
                            'if',
                            ['!=', job, 0],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', job], 0]]],
                                [store, i64, ['i64->ptr', job], 0, 0],
                                [store, i64, ['i64->ptr', qhd], 0, nxt],
                                ['if', ['==', nxt, 0], [store, i64, ['i64->ptr', qtl], 0, 0]],
                                [xadd, i64, ['i64->ptr', qln], 0, -1]
                            ],
                            ['set!', seq, [load, i64, ['i64->ptr', qft], 0]]
                        ],
                        ['call-void', "rt_spin_unlock", qlk],
                        [
                            'if',
                            ['==', job, 0],
                            [
                                progn,
                                [
                                    impl,
                                    [
                                        'acr-lib',
                                        ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_lib_stopping"]], 0], 0], [break]]
                                    ]
                                ],
                                ['sys-void', futex, qft, 128, seq, 0, 0, 0],
                                [continue]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [jp, ptr, ['i64->ptr', job]],
                                [kind, i64, [load, i64, jp, 8]],
                                [a0, i64, [load, i64, jp, 16]],
                                [a1, i64, [load, i64, jp, 24]],
                                [a2, i64, [load, i64, jp, 32]],
                                [a3, i64, [load, i64, jp, 40]],
                                [a4, i64, [load, i64, jp, 48]],
                                [a5, i64, [load, i64, jp, 56]]
                            ],
                            ['call-void', "rt_acr_ctrl_free", job],
                            [
                                'if',
                                ['==', kind, 1],
                                [
                                    'let',
                                    [[now, i64, [call, "rt_w1s_now_ns"]]],
                                    [
                                        'if',
                                        ['and', ['!=', a0, 0], ['>=', now, 0]],
                                        [
                                            'let',
                                            [[dl, i64, ['+', now, 250000000]]],
                                            [store, i32, ['i64->ptr', fbuf], 0, [trunc, i32, 2147483650]],
                                            [store, i64, ['i64->ptr', fbuf], 4, a1],
                                            [store, i64, ['i64->ptr', fbuf], 12, a2],
                                            [store, i64, ['i64->ptr', fbuf], 20, a3],
                                            [store, i64, ['i64->ptr', fbuf], 28, a4],
                                            [store, i64, ['i64->ptr', fbuf], 36, 0],
                                            ['call-void', "rt_spin_lock", a0],
                                            [
                                                'let',
                                                [[cfd, i64, ['load-acq', i64, ['i64->ptr', a0], 8]]],
                                                [
                                                    'if',
                                                    ['>=', cfd, 0],
                                                    [
                                                        'if',
                                                        ['<=', [call, "rt_acr_ctrl_write_exact", cfd, fbuf, 44, dl], 0],
                                                        ['sys-void', shutdown, cfd, 2]
                                                    ]
                                                ]
                                            ],
                                            ['call-void', "rt_spin_unlock", a0]
                                        ]
                                    ],
                                    ['if', ['!=', a0, 0], ['call-void', "rt_acr_conn_release", a0]]
                                ]
                            ],
                            [
                                'if',
                                ['==', kind, 2],
                                [
                                    'let',
                                    [[peer, i64, [call, "rt_w2p_peer_lookup", a0]], [now, i64, [call, "rt_w1s_now_ns"]]],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', peer, 0],
                                            ['>=', now, 0],
                                            ['==', ['load-acq', i64, ['i64->ptr', peer], 32], a5],
                                            ['>=', ['load-acq', i64, ['i64->ptr', peer], 8], 0]
                                        ],
                                        [
                                            'let',
                                            [[dl, i64, ['+', now, 250000000]]],
                                            [store, i32, ['i64->ptr', fbuf], 0, [trunc, i32, 2147483651]],
                                            [store, i64, ['i64->ptr', fbuf], 4, a1],
                                            [store, i64, ['i64->ptr', fbuf], 12, a4],
                                            [store, i64, ['i64->ptr', fbuf], 20, a2],
                                            [store, i64, ['i64->ptr', fbuf], 28, a3],
                                            [store, i64, ['i64->ptr', fbuf], 36, 0],
                                            [
                                                'if',
                                                ['==', [call, "rt_acr_node_lock_peer", peer, dl], 0],
                                                [
                                                    'let',
                                                    [
                                                        [pfd, i64, ['load-acq', i64, ['i64->ptr', peer], 8]],
                                                        [pgen, i64, ['load-acq', i64, ['i64->ptr', peer], 32]],
                                                        [dropped, i64, 0]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['>=', pfd, 0], ['==', pgen, a5]],
                                                        [
                                                            'if',
                                                            ['<', [call, "rt_acr_ctrl_write_exact", pfd, fbuf, 44, dl], 0],
                                                            [progn, ['call-void', "rt_acr_node_drop_fd_locked", peer, pfd], ['set!', dropped, 1]]
                                                        ]
                                                    ],
                                                    ['call-void', "rt_spin_unlock", ['+', peer, 16]],
                                                    ['if', ['!=', dropped, 0], ['call-void', "rt_acr_rmon_flush_node_gen", a0, a5]]
                                                ]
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
            "rt_acr_ctrl_ensure",
            nil,
            '->',
            nil,
            [attrs, noguard],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_ctrl_inited"]], 0], 0], [ret]],
            [
                'let',
                [[lk, i64, ['sym-addr', "acr_ctrl_init_lock"]]],
                ['call-void', "rt_spin_lock", lk],
                [
                    'if',
                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_ctrl_inited"]], 0], 0],
                    [progn, ['call-void', "rt_spin_unlock", lk], [ret]]
                ],
                [
                    impl,
                    [
                        apple,
                        [
                            'let',
                            [
                                [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                            ],
                            ['if', ['==', tc, 0], [progn, ['call-void', "rt_spin_unlock", lk], [ret]]],
                            [
                                'if',
                                ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_ctrl_worker_entry"], 0, tc, tid_out], 0],
                                [progn, ['sys-void', munmap, tc, 131072], ['call-void', "rt_spin_unlock", lk], [ret]]
                            ]
                        ]
                    ],
                    [
                        android,
                        [
                            'let',
                            [
                                [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                            ],
                            ['if', ['==', tc, 0], [progn, ['call-void', "rt_spin_unlock", lk], [ret]]],
                            [
                                'if',
                                ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_ctrl_worker_entry"], 0, tc, tid_out], 0],
                                [progn, ['sys-void', munmap, tc, 131072], ['call-void', "rt_spin_unlock", lk], [ret]]
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            'let',
                            [[stk, i64, [sys, mmap, 0, 524288, 3, 34, -1, 0]]],
                            [
                                'if',
                                ['or', ['<=', stk, 0], ['u>', stk, -4096]],
                                [progn, ['call-void', "rt_spin_unlock", lk], [ret]]
                            ],
                            ['sys-void', mprotect, stk, 4096, 0],
                            [
                                'let',
                                [[tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, ['+', stk, 65536], 0, 0, 0]]],
                                [
                                    'if',
                                    ['==', tc, 0],
                                    [progn, ['sys-void', munmap, stk, 524288], ['call-void', "rt_spin_unlock", lk], [ret]]
                                ],
                                [
                                    'let',
                                    [
                                        [
                                            tid,
                                            i64,
                                            [call, "rt_clone_thread", ['sym-addr', "rt_acr_ctrl_worker_entry"], 0, ['+', stk, 524272], tc]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['<', tid, 0],
                                        [
                                            progn,
                                            ['sys-void', munmap, tc, 131072],
                                            ['sys-void', munmap, stk, 524288],
                                            ['call-void', "rt_spin_unlock", lk],
                                            [ret]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_ctrl_inited"]], 0, 1],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ],
        [
            routine,
            "rt_acr_ctrl_submit",
            [[job, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', job, 0], [ret, 0]],
            ['call-void', "rt_acr_ctrl_ensure"],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_ctrl_inited"]], 0], 0], [ret, 0]],
            [
                'let',
                [
                    [qlk, i64, ['sym-addr', "acr_ctrl_q_lock"]],
                    [qhd, i64, ['sym-addr', "acr_ctrl_q_head"]],
                    [qtl, i64, ['sym-addr', "acr_ctrl_q_tail"]],
                    [qft, i64, ['sym-addr', "acr_ctrl_q_futex"]],
                    [qln, i64, ['sym-addr', "acr_ctrl_q_len"]]
                ],
                [store, i64, ['i64->ptr', job], 0, 0],
                ['call-void', "rt_spin_lock", qlk],
                [
                    'if',
                    ['>=', [load, i64, ['i64->ptr', qln], 0], 16384],
                    [progn, ['call-void', "rt_spin_unlock", qlk], [ret, 0]]
                ],
                [
                    'let',
                    [[tl, i64, [load, i64, ['i64->ptr', qtl], 0]]],
                    [
                        'if',
                        ['==', tl, 0],
                        [progn, [store, i64, ['i64->ptr', qhd], 0, job], [store, i64, ['i64->ptr', qtl], 0, job]],
                        [progn, [store, i64, ['i64->ptr', tl], 0, job], [store, i64, ['i64->ptr', qtl], 0, job]]
                    ]
                ],
                [xadd, i64, ['i64->ptr', qln], 0, 1],
                [xadd, i64, ['i64->ptr', qft], 0, 1],
                ['call-void', "rt_spin_unlock", qlk],
                ['sys-void', futex, qft, 129, 1, 0, 0, 0],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_node_send_down_async",
            [[conn, i64], [remote_pid, i64], [watcher_lid, i64], [ref, i64], [reason_code, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[job, i64, [call, "rt_acr_ctrl_alloc"]]],
                [
                    'if',
                    ['==', job, 0],
                    [progn, ['if', ['!=', conn, 0], ['call-void', "rt_acr_conn_release", conn]], [ret]]
                ],
                [
                    'let',
                    [[jp, ptr, ['i64->ptr', job]]],
                    [store, i64, jp, 8, 1],
                    [store, i64, jp, 16, conn],
                    [store, i64, jp, 24, remote_pid],
                    [store, i64, jp, 32, watcher_lid],
                    [store, i64, jp, 40, ref],
                    [store, i64, jp, 48, reason_code],
                    [store, i64, jp, 56, 0],
                    [
                        'if',
                        ['==', [call, "rt_acr_ctrl_submit", job], 0],
                        [
                            progn,
                            ['call-void', "rt_acr_ctrl_free", job],
                            ['if', ['!=', conn, 0], ['call-void', "rt_acr_conn_release", conn]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_node_send_demon_async",
            [
                [raw_pid, i64],
                [dst_node, i64],
                [watcher_node, i64],
                [watcher_lid, i64],
                [ref, i64],
                [conn_gen, i64]
            ],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[job, i64, [call, "rt_acr_ctrl_alloc"]]],
                ['if', ['==', job, 0], [ret]],
                [
                    'let',
                    [[jp, ptr, ['i64->ptr', job]]],
                    [store, i64, jp, 8, 2],
                    [store, i64, jp, 16, dst_node],
                    [store, i64, jp, 24, raw_pid],
                    [store, i64, jp, 32, watcher_lid],
                    [store, i64, jp, 40, ref],
                    [store, i64, jp, 48, watcher_node],
                    [store, i64, jp, 56, conn_gen],
                    ['if', ['==', [call, "rt_acr_ctrl_submit", job], 0], ['call-void', "rt_acr_ctrl_free", job]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_peer_watch_read_hdr",
            [[fd, i64], [buf, i64], [peer, i64], [my_gen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [off, i64, 0],
                    [dl, i64, 0],
                    [pfd_i, i64, ['ptr->i64', [alloca, 8]]],
                    [ts_i, i64, ['ptr->i64', [alloca, 16]]]
                ],
                [
                    while,
                    ['<', off, 12],
                    [
                        'let',
                        [[rc, i64, [sys, recvfrom, fd, ['+', buf, off], ['-', 12, off], 64, 0, 0]]],
                        [
                            'if',
                            ['>', rc, 0],
                            [
                                progn,
                                [
                                    'if',
                                    ['==', off, 0],
                                    [
                                        'let',
                                        [[now0, i64, [call, "rt_w1s_now_ns"]]],
                                        ['if', ['<', now0, 0], [ret, 0]],
                                        ['set!', dl, ['+', now0, 5000000000]]
                                    ]
                                ],
                                ['set!', off, ['+', off, rc]]
                            ],
                            [
                                'if',
                                ['!=', rc, -4],
                                [
                                    progn,
                                    ['if', ['or', ['==', rc, 0], ['!=', rc, -11]], [ret, 0]],
                                    [
                                        'if',
                                        ['==', off, 0],
                                        [progn, [store, i64, ['i64->ptr', ts_i], 0, 5], [store, i64, ['i64->ptr', ts_i], 8, 0]],
                                        [
                                            'let',
                                            [[now, i64, [call, "rt_w1s_now_ns"]]],
                                            ['if', ['or', ['<', now, 0], ['>=', now, dl]], [ret, 0]],
                                            [
                                                'let',
                                                [['rem', i64, ['-', dl, now]]],
                                                [store, i64, ['i64->ptr', ts_i], 0, [udiv, 'rem', 1000000000]],
                                                [store, i64, ['i64->ptr', ts_i], 8, [urem, 'rem', 1000000000]]
                                            ]
                                        ]
                                    ],
                                    [store, i32, ['i64->ptr', pfd_i], 0, [trunc, i32, fd]],
                                    [store, i16, ['i64->ptr', pfd_i], 4, [trunc, i16, 1]],
                                    [store, i16, ['i64->ptr', pfd_i], 6, [trunc, i16, 0]],
                                    [
                                        'let',
                                        [[prc, i64, [sys, ppoll, pfd_i, 1, ts_i, 0, 8]]],
                                        ['if', ['==', prc, -4], [continue]],
                                        ['if', ['<', prc, 0], [ret, 0]],
                                        [
                                            'if',
                                            ['==', prc, 0],
                                            [
                                                'if',
                                                ['!=', off, 0],
                                                [ret, 0],
                                                [
                                                    'if',
                                                    [
                                                        'or',
                                                        ['!=', ['load-acq', i64, ['i64->ptr', peer], 8], fd],
                                                        ['!=', ['load-acq', i64, ['i64->ptr', peer], 32], my_gen]
                                                    ],
                                                    [ret, 0]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_peer_watch_loop",
            [[ctx, i64]],
            '->',
            nil,
            [attrs, noguard],
            [impl, ['acr-lib', ['call-void', "rt_acr_lib_thr_forget"]]],
            [
                'let*',
                [
                    [my_fd, i64, [load, i64, ['i64->ptr', ctx], 0]],
                    [peer, i64, [load, i64, ['i64->ptr', ctx], 8]],
                    [peer_nid, i64, [load, i64, ['i64->ptr', ctx], 24]],
                    [my_gen, i64, [load, i64, ['i64->ptr', ctx], 32]],
                    [hdr_i, i64, ['ptr->i64', [alloca, 16]]],
                    [body_i, i64, ['ptr->i64', [alloca, 32]]]
                ],
                ['call-void', "rt_acr_conn_release", ctx],
                [
                    while,
                    ['==', 1, 1],
                    ['if', ['==', [call, "rt_acr_peer_watch_read_hdr", my_fd, hdr_i, peer, my_gen], 0], [break]],
                    [
                        'let*',
                        [
                            [hp, ptr, ['i64->ptr', hdr_i]],
                            [tag, i64, [zext, i64, [load, i32, hp, 0]]],
                            [rpid, i64, [load, i64, hp, 4]]
                        ],
                        [
                            'if',
                            ['==', tag, 2147483650],
                            [
                                progn,
                                ['if', ['==', [call, "rt_acr_node_read_exact_dl", my_fd, body_i, 32, 5000000000], 0], [break]],
                                [
                                    'let*',
                                    [
                                        [bp, ptr, ['i64->ptr', body_i]],
                                        [ref, i64, [load, i64, bp, 8]],
                                        [reason, i64, [load, i64, bp, 16]]
                                    ],
                                    ['call-void', "rt_acr_rmon_handle_down", peer_nid, my_gen, ref, rpid, reason]
                                ]
                            ],
                            [break]
                        ]
                    ]
                ],
                [
                    'if',
                    [
                        'and',
                        ['==', ['load-acq', i64, ['i64->ptr', peer], 8], my_fd],
                        ['==', ['load-acq', i64, ['i64->ptr', peer], 32], my_gen]
                    ],
                    [
                        'let',
                        [[locked, i64, 0]],
                        [
                            while,
                            ['==', locked, 0],
                            [
                                'let',
                                [[now, i64, [call, "rt_w1s_now_ns"]]],
                                [
                                    'if',
                                    ['==', [call, "rt_acr_node_lock_peer", peer, ['if', ['<', now, 0], 1, ['+', now, 1000000000]]], 0],
                                    ['set!', locked, 1],
                                    [
                                        'if',
                                        [
                                            'or',
                                            ['!=', ['load-acq', i64, ['i64->ptr', peer], 8], my_fd],
                                            ['!=', ['load-acq', i64, ['i64->ptr', peer], 32], my_gen]
                                        ],
                                        [break]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', locked, 0],
                            [
                                progn,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', ['load-acq', i64, ['i64->ptr', peer], 8], my_fd],
                                        ['==', ['load-acq', i64, ['i64->ptr', peer], 32], my_gen]
                                    ],
                                    [
                                        progn,
                                        ['store-rel', i64, ['i64->ptr', peer], 8, -1],
                                        ['call-void', "rt_acr_reactor_del_fd", my_fd, 0]
                                    ]
                                ],
                                ['call-void', "rt_spin_unlock", ['+', peer, 16]]
                            ]
                        ]
                    ]
                ],
                ['sys-void', close, my_fd],
                ['call-void', "rt_acr_rmon_flush_node_gen", peer_nid, my_gen],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [sb, i64, [load, i64, ['i64->ptr', tc], 584]],
                        [ssz, i64, [load, i64, ['i64->ptr', tc], 592]],
                        [tid, i64, [sys, gettid]]
                    ],
                    [
                        impl,
                        [apple, ['if', ['>', tid, 0], ['call-void', "rt_w2p_dead_push", sb, ssz, tc, tid]]],
                        [android, ['if', ['>', tid, 0], ['call-void', "rt_w2p_dead_push", sb, ssz, tc, tid]]],
                        [
                            portable,
                            ['if', ['and', ['!=', sb, 0], ['>', tid, 0]], ['call-void', "rt_w2p_dead_push", sb, ssz, tc, tid]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_node_read_hdr",
            [[fd, i64], [buf, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[off, i64, 0], [rc, i64, 0]],
                [
                    while,
                    ['<', off, 12],
                    ['set!', rc, [sys, read, fd, ['+', buf, off], ['-', 12, off]]],
                    [
                        'if',
                        ['>', rc, 0],
                        ['set!', off, ['+', off, rc]],
                        ['if', ['and', ['!=', rc, -4], ['or', ['!=', rc, -11], ['!=', off, 0]]], [ret, 0]]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_node_conn_loop",
            [[fd, i64]],
            '->',
            nil,
            [attrs, noguard],
            [impl, ['acr-lib', ['call-void', "rt_acr_lib_thr_forget"]]],
            [
                'let',
                [[hs_ok, i64, 0], [tok, i64, 0], [claimed, i64, 0], [conn, i64, 0]],
                [
                    'if',
                    ['u<', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_tcp_conn_cnt"]], 0], 128],
                    ['set!', hs_ok, [call, "rt_w2p_nsec_server_hs", fd]]
                ],
                [
                    'if',
                    ['!=', hs_ok, 1],
                    [call, "rt_w2p_hs_rel", fd],
                    [
                        progn,
                        ['set!', conn, [call, "rt_acr_conn_alloc"]],
                        [
                            'if',
                            ['!=', conn, 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', conn], 8, fd],
                                [store, i64, ['i64->ptr', conn], 24, -1],
                                [store, i64, ['i64->ptr', conn], 32, 0],
                                ['set!', tok, [call, "rt_w2p_cpend_claim"]],
                                ['set!', claimed, 1],
                                [
                                    'let',
                                    [
                                        [hdr_i, i64, ['ptr->i64', [alloca, 16]]],
                                        [body_i, i64, ['ptr->i64', [alloca, 32]]],
                                        [bgt_i, i64, ['ptr->i64', [alloca, 24]]]
                                    ],
                                    [
                                        while,
                                        ['==', 1, 1],
                                        ['if', ['==', [call, "rt_acr_node_read_hdr", fd, hdr_i], 0], [break]],
                                        [
                                            'let*',
                                            [
                                                [hp, ptr, ['i64->ptr', hdr_i]],
                                                [plen, i64, [zext, i64, [load, i32, hp, 0]]],
                                                [dst_pid, i64, [load, i64, hp, 4]]
                                            ],
                                            [
                                                'if',
                                                ['==', plen, 2147483649],
                                                [
                                                    progn,
                                                    ['if', ['==', [call, "rt_acr_node_read_exact_dl", fd, body_i, 32, 5000000000], 0], [break]],
                                                    [
                                                        'let*',
                                                        [
                                                            [bp, ptr, ['i64->ptr', body_i]],
                                                            [wn, i64, [load, i64, bp, 0]],
                                                            [wl, i64, [load, i64, bp, 8]],
                                                            [ref, i64, [load, i64, bp, 16]],
                                                            [dst_node, i64, [shr, dst_pid, 32]],
                                                            [dst_local, i64, ['and', dst_pid, 4294967295]],
                                                            [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                                                            [cpn, i64, [load, i64, ['i64->ptr', conn], 24]]
                                                        ],
                                                        ['if', ['or', ['<', wn, 0], ['u>', wn, 4294967295], ['<=', wl, 0], ['<=', ref, 0]], [break]],
                                                        ['if', ['<', cpn, 0], [store, i64, ['i64->ptr', conn], 24, wn], ['if', ['!=', cpn, wn], [break]]],
                                                        [
                                                            'let',
                                                            [
                                                                [
                                                                    st,
                                                                    i64,
                                                                    [
                                                                        'if',
                                                                        ['==', dst_node, my_node],
                                                                        [call, "rt_acr_rwatch_attach", dst_local, dst_pid, wn, wl, ref, conn],
                                                                        0
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                'if',
                                                                ['==', st, 0],
                                                                [
                                                                    progn,
                                                                    [xadd, i64, ['i64->ptr', conn], 16, 1],
                                                                    ['call-void', "rt_acr_node_send_down_async", conn, dst_pid, wl, ref, 2]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['<', st, 0],
                                                                    [
                                                                        progn,
                                                                        [xadd, i64, ['i64->ptr', conn], 16, 1],
                                                                        ['call-void', "rt_acr_node_send_down_async", conn, dst_pid, wl, ref, 3]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [continue]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['==', plen, 2147483651],
                                                [
                                                    progn,
                                                    ['if', ['==', [call, "rt_acr_node_read_exact_dl", fd, body_i, 32, 5000000000], 0], [break]],
                                                    [
                                                        'let*',
                                                        [
                                                            [bp, ptr, ['i64->ptr', body_i]],
                                                            [wn, i64, [load, i64, bp, 0]],
                                                            [wl, i64, [load, i64, bp, 8]],
                                                            [ref, i64, [load, i64, bp, 16]],
                                                            [dst_local, i64, ['and', dst_pid, 4294967295]],
                                                            [cpn, i64, [load, i64, ['i64->ptr', conn], 24]]
                                                        ],
                                                        ['if', ['or', ['<', wn, 0], ['u>', wn, 4294967295], ['<=', wl, 0], ['<=', ref, 0]], [break]],
                                                        [
                                                            'if',
                                                            ['>=', cpn, 0],
                                                            [
                                                                'if',
                                                                ['!=', cpn, wn],
                                                                [break],
                                                                ['call-void', "rt_acr_rwatch_remove", conn, dst_local, wn, wl, ref]
                                                            ]
                                                        ]
                                                    ],
                                                    [continue]
                                                ]
                                            ],
                                            ['if', ['u>', plen, 16777216], [break]],
                                            ['if', ['==', [call, "rt_w2p_tcl_reserve", fd, tok, plen], 0], [break]],
                                            [
                                                'let',
                                                [[msg, i64, [call, "rt_w2p_msg_alloc", plen]]],
                                                [
                                                    'if',
                                                    ['==', msg, 0],
                                                    [
                                                        'let*',
                                                        [
                                                            [raw_ab, i64, ['and', ['+', plen, 4119], -4096]],
                                                            [nsz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                                                            [ab, i64, ['if', ['<=', raw_ab, nsz], nsz, raw_ab]],
                                                            [cidx, i64, ['and', tok, 255]],
                                                            [cgen0, i64, [shr, tok, 8]]
                                                        ],
                                                        [xadd, i64, ['i64->ptr', ['sym-addr', "rt_remote_pend"]], 0, ['-', 0, ab]],
                                                        [
                                                            'if',
                                                            ['!=', cidx, 0],
                                                            [
                                                                'let',
                                                                [[csp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_conn_pend"], [shl, cidx, 3]]]]],
                                                                [
                                                                    while,
                                                                    ['==', 1, 1],
                                                                    [
                                                                        'let*',
                                                                        [
                                                                            [cur, i64, ['load-acq', i64, csp, 0]],
                                                                            [cg, i64, ['and', [shr, cur, 48], 8191]],
                                                                            [cnt, i64, ['and', cur, 1099511627775]]
                                                                        ],
                                                                        ['if', ['or', ['!=', cg, cgen0], ['u<', cnt, ab]], [break]],
                                                                        ['let-mv', [[old, i64], [ok, b1]], [cas, i64, csp, 0, cur, ['-', cur, ab]], ['if', ok, [break]]]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [break]
                                                    ]
                                                ],
                                                [store, i64, ['i64->ptr', msg], 16, ['or', [shl, 1, 62], [shl, 1, 61], [shl, tok, 32], plen]],
                                                [
                                                    'if',
                                                    ['and', ['>', plen, 0], ['==', [call, "rt_w2p_read_exact", fd, ['+', msg, 24], plen], 0]],
                                                    [progn, ['call-void', "rt_w2p_msg_free", msg], [break]]
                                                ],
                                                [store, i64, ['i64->ptr', bgt_i], 0, 1024],
                                                [store, i64, ['i64->ptr', bgt_i], 8, 262144],
                                                [store, i64, ['i64->ptr', bgt_i], 16, 65536],
                                                [
                                                    'let',
                                                    [[vend, i64, [call, "rt_w2p_validate_wire", ['+', msg, 24], ['+', ['+', msg, 24], plen], 0, bgt_i]]],
                                                    [
                                                        'if',
                                                        ['!=', vend, ['+', ['+', msg, 24], plen]],
                                                        [progn, ['call-void', "rt_w2p_msg_free", msg], [break]]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [
                                                        [dst_node, i64, [shr, dst_pid, 32]],
                                                        [dst_local, i64, ['and', dst_pid, 4294967295]],
                                                        [my_node, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['==', dst_node, my_node],
                                                        [
                                                            'let',
                                                            [[act, i64, [call, "rt_acr_tbl_lookup", dst_local]]],
                                                            [
                                                                'if',
                                                                ['!=', act, 0],
                                                                [
                                                                    'let',
                                                                    [
                                                                        [dres, i64, [call, "rt_acr_deliver_msg", act, msg, 0]],
                                                                        [tries, i64, 0],
                                                                        [bts_i, i64, ['ptr->i64', [alloca, 16]]]
                                                                    ],
                                                                    [store, i64, ['i64->ptr', bts_i], 0, 0],
                                                                    [store, i64, ['i64->ptr', bts_i], 8, 1000000],
                                                                    [
                                                                        while,
                                                                        ['and', ['==', dres, -1], ['<', tries, 2000]],
                                                                        ['sys-void', nanosleep, bts_i, 0],
                                                                        ['set!', dres, [call, "rt_acr_deliver_msg", act, msg, 0]],
                                                                        ['set!', tries, ['+', tries, 1]]
                                                                    ],
                                                                    ['call-void', "rt_acr_desc_release", act],
                                                                    [
                                                                        'if',
                                                                        ['<=', dres, 0],
                                                                        [progn, ['call-void', "rt_w2p_msg_free", msg], ['if', ['==', dres, -1], [break]]]
                                                                    ]
                                                                ],
                                                                ['call-void', "rt_w2p_msg_free", msg]
                                                            ]
                                                        ],
                                                        ['call-void', "rt_w2p_msg_free", msg]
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
                    'if',
                    ['and', ['!=', claimed, 0], ['!=', ['and', tok, 255], 0]],
                    [
                        'let*',
                        [
                            [idx, i64, ['and', tok, 255]],
                            [sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_conn_pend"], [shl, idx, 3]]]]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let',
                                [[cur, i64, ['load-acq', i64, sp, 0]]],
                                [
                                    'let-mv',
                                    [[old, i64], [ok, b1]],
                                    [cas, i64, sp, 0, cur, ['and', cur, ['xor', -1, [shl, 1, 62]]]],
                                    ['if', ok, [break]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['if', ['==', hs_ok, 1], [xadd, i64, ['i64->ptr', ['sym-addr', "rt_tcp_conn_cnt"]], 0, -1]],
                [
                    'if',
                    ['!=', conn, 0],
                    [
                        progn,
                        ['call-void', "rt_acr_rwatch_purge_conn", conn],
                        ['call-void', "rt_acr_conn_close", conn],
                        ['call-void', "rt_acr_conn_release", conn]
                    ],
                    ['sys-void', close, fd]
                ],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [sb, i64, [load, i64, ['i64->ptr', tc], 584]],
                        [ssz, i64, [load, i64, ['i64->ptr', tc], 592]],
                        [tid, i64, [sys, gettid]]
                    ],
                    [
                        impl,
                        [apple, ['if', ['>', tid, 0], ['call-void', "rt_w2p_dead_push", sb, ssz, tc, tid]]],
                        [android, ['if', ['>', tid, 0], ['call-void', "rt_w2p_dead_push", sb, ssz, tc, tid]]],
                        [
                            portable,
                            ['if', ['and', ['!=', sb, 0], ['>', tid, 0]], ['call-void', "rt_w2p_dead_push", sb, ssz, tc, tid]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_node_accept_loop",
            [[lfd, i64]],
            '->',
            nil,
            [attrs, noguard],
            [impl, ['acr-lib', ['call-void', "rt_acr_lib_thr_forget"]]],
            [
                'let',
                [[one_i, i64, ['ptr->i64', [alloca, 4]]], [ts_i, i64, ['ptr->i64', [alloca, 16]]]],
                [store, i32, ['i64->ptr', one_i], 0, [trunc, i32, 1]],
                [store, i64, ['i64->ptr', ts_i], 0, 0],
                [store, i64, ['i64->ptr', ts_i], 8, 50000000],
                [
                    while,
                    ['==', 1, 1],
                    ['call-void', "rt_w2p_reap_dead_threads"],
                    [
                        'let',
                        [[cfd, i64, [sys, accept4, lfd, 0, 0, 524288]]],
                        ['if', ['==', cfd, -4], [continue]],
                        [
                            'if',
                            ['<', cfd, 0],
                            [
                                progn,
                                ['if', ['or', ['==', cfd, -9], ['==', cfd, -22], ['==', cfd, -88]], [break]],
                                ['sys-void', nanosleep, ts_i, 0],
                                [continue]
                            ]
                        ],
                        ['if', ['==', [call, "rt_w2p_hs_reg", cfd], 0], [progn, ['sys-void', close, cfd], [continue]]],
                        ['sys-void', setsockopt, cfd, 6, 1, one_i, 4],
                        [
                            impl,
                            [
                                apple,
                                [
                                    'let',
                                    [
                                        [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                        [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                                    ],
                                    ['if', ['==', tc, 0], [progn, [call, "rt_w2p_hs_rel", cfd], ['sys-void', close, cfd], [continue]]],
                                    [store, i64, ['i64->ptr', tc], 584, 0],
                                    [store, i64, ['i64->ptr', tc], 592, 0],
                                    [
                                        'if',
                                        ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_node_conn_loop"], cfd, tc, tid_out], 0],
                                        [progn, ['sys-void', munmap, tc, 131072], [call, "rt_w2p_hs_rel", cfd], ['sys-void', close, cfd]]
                                    ]
                                ]
                            ],
                            [
                                android,
                                [
                                    'let',
                                    [
                                        [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                        [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                                    ],
                                    ['if', ['==', tc, 0], [progn, [call, "rt_w2p_hs_rel", cfd], ['sys-void', close, cfd], [continue]]],
                                    [store, i64, ['i64->ptr', tc], 584, 0],
                                    [store, i64, ['i64->ptr', tc], 592, 0],
                                    [
                                        'if',
                                        ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_node_conn_loop"], cfd, tc, tid_out], 0],
                                        [progn, ['sys-void', munmap, tc, 131072], [call, "rt_w2p_hs_rel", cfd], ['sys-void', close, cfd]]
                                    ]
                                ]
                            ],
                            [
                                portable,
                                [
                                    'let',
                                    [[stk, i64, [sys, mmap, 0, 2097152, 3, 34, -1, 0]]],
                                    [
                                        'if',
                                        ['or', ['<=', stk, 0], ['u>', stk, -4096]],
                                        [progn, [call, "rt_w2p_hs_rel", cfd], ['sys-void', close, cfd], [continue]]
                                    ],
                                    ['sys-void', mprotect, stk, 4096, 0],
                                    [
                                        'let',
                                        [[tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, ['+', stk, 131072], 0, 0, 0]]],
                                        [
                                            'if',
                                            ['==', tc, 0],
                                            [
                                                progn,
                                                ['sys-void', munmap, stk, 2097152],
                                                [call, "rt_w2p_hs_rel", cfd],
                                                ['sys-void', close, cfd],
                                                [continue]
                                            ]
                                        ],
                                        [store, i64, ['i64->ptr', tc], 584, stk],
                                        [store, i64, ['i64->ptr', tc], 592, 2097152],
                                        [
                                            'let',
                                            [
                                                [
                                                    tid,
                                                    i64,
                                                    [call, "rt_clone_thread", ['sym-addr', "rt_acr_node_conn_loop"], cfd, ['+', stk, 2097136], tc]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['<', tid, 0],
                                                [
                                                    progn,
                                                    ['sys-void', munmap, tc, 131072],
                                                    ['sys-void', munmap, stk, 2097152],
                                                    [call, "rt_w2p_hs_rel", cfd],
                                                    ['sys-void', close, cfd]
                                                ]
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
            "rt_acr_node_listen",
            [[node_id, val], [port, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[wn, i64, ['val->i64', node_id]], [wp, i64, ['val->i64', port]]],
                [
                    'if',
                    ['or', ['!=', ['and', wn, 7], 0], ['!=', ['and', wp, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[ni, i64, [sar, wn, 3]], [pi, i64, [sar, wp, 3]]],
                    [
                        'if',
                        ['or', ['==', ni, 0], ['==', ni, 4294967295]],
                        [progn, ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_id0"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['or', ['<', ni, 0], ['u>', ni, 4294967295], ['<', pi, 0], ['>', pi, 65535]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let-mv',
                        [[ck_p, i64], [ck_l, i64]],
                        [call, "rt_w2p_cookie_get"],
                        [
                            'if',
                            ['==', ck_p, 0],
                            [progn, ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_cookie"]], [ret, [nil]]]
                        ]
                    ],
                    [
                        'let',
                        [
                            [baddr, i64, [call, "rt_w2p_bind_addr"]],
                            [claim_a, i64, ['sym-addr', "acr_node_listen_claimed"]],
                            [wts_i, i64, ['ptr->i64', [alloca, 16]]],
                            [spins, i64, 0]
                        ],
                        ['call-void', "rt_w2p_enter_multicore"],
                        ['call-void', "rt_acr_ensure_sched"],
                        [store, i64, ['i64->ptr', wts_i], 0, 0],
                        [store, i64, ['i64->ptr', wts_i], 8, 100000],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let-mv',
                                [[old_c, i64], [claimed_ok, b1]],
                                [cas, i64, ['i64->ptr', claim_a], 0, 0, 1],
                                ['if', claimed_ok, [break]],
                                [
                                    'if',
                                    ['==', old_c, 2],
                                    [
                                        'let',
                                        [
                                            [cur_nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                                            [cur_port, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_port"]], 0]]
                                        ],
                                        [
                                            'if',
                                            ['and', ['==', ni, cur_nid], ['or', ['==', pi, 0], ['==', pi, cur_port]]],
                                            [ret, [true]],
                                            [progn, ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_relisten"]], [ret, [nil]]]
                                        ]
                                    ]
                                ],
                                ['set!', spins, ['+', spins, 1]],
                                [
                                    'if',
                                    ['>', spins, 100000],
                                    [progn, ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_relisten"]], [ret, [nil]]]
                                ],
                                ['sys-void', nanosleep, wts_i, 0]
                            ]
                        ],
                        [
                            'let',
                            [
                                [cur_nid, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]],
                                [cur_lfd, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]
                            ],
                            [
                                'if',
                                ['or', ['and', ['!=', cur_nid, 0], ['!=', cur_nid, ni]], ['>=', cur_lfd, 0]],
                                [
                                    progn,
                                    ['store-rel', i64, ['i64->ptr', claim_a], 0, 0],
                                    ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_relisten"]],
                                    [ret, [nil]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[fd, i64, [sys, socket, 2, 524289, 0]]],
                            [
                                'if',
                                ['<', fd, 0],
                                [
                                    progn,
                                    ['store-rel', i64, ['i64->ptr', claim_a], 0, 0],
                                    ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_net_err"]],
                                    [ret, [nil]]
                                ]
                            ],
                            [
                                'let',
                                [
                                    [one, ptr, [alloca, 4]],
                                    [sa, ptr, [alloca, 16]],
                                    [sa_out_i, i64, ['ptr->i64', [alloca, 16]]],
                                    [alen_i, i64, ['ptr->i64', [alloca, 8]]],
                                    [bport, i64, pi]
                                ],
                                [store, i32, one, 0, [trunc, i32, 1]],
                                ['sys-void', setsockopt, fd, 1, 2, ['ptr->i64', one], 4],
                                [memset, sa, [trunc, i8, 0], 16],
                                [store, i16, sa, 0, [trunc, i16, 2]],
                                [store, i8, sa, 2, [trunc, i8, [shr, pi, 8]]],
                                [store, i8, sa, 3, [trunc, i8, pi]],
                                [store, i32, sa, 4, [trunc, i32, baddr]],
                                [
                                    'if',
                                    ['<', [sys, bind, fd, ['ptr->i64', sa], 16], 0],
                                    [
                                        progn,
                                        ['sys-void', close, fd],
                                        ['store-rel', i64, ['i64->ptr', claim_a], 0, 0],
                                        ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_bind_err"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['<', [sys, listen, fd, 64], 0],
                                    [
                                        progn,
                                        ['sys-void', close, fd],
                                        ['store-rel', i64, ['i64->ptr', claim_a], 0, 0],
                                        ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_bind_err"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                [memset, ['i64->ptr', sa_out_i], [trunc, i8, 0], 16],
                                [store, i32, ['i64->ptr', alen_i], 0, [trunc, i32, 16]],
                                [
                                    'if',
                                    ['>=', [call, "rt_acr_sys_getsockname", fd, sa_out_i, alen_i], 0],
                                    [
                                        'set!',
                                        bport,
                                        [
                                            'or',
                                            [shl, [zext, i64, [load, i8, ['i64->ptr', sa_out_i], 2]], 8],
                                            [zext, i64, [load, i8, ['i64->ptr', sa_out_i], 3]]
                                        ]
                                    ]
                                ],
                                [
                                    impl,
                                    [
                                        apple,
                                        [
                                            'let',
                                            [
                                                [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                                            ],
                                            [
                                                'if',
                                                ['==', tc, 0],
                                                [
                                                    progn,
                                                    ['sys-void', close, fd],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0, 0],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0, ni],
                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_port"]], 0, bport],
                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, fd],
                                            [
                                                'if',
                                                ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_node_accept_loop"], fd, tc, tid_out], 0],
                                                [
                                                    progn,
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_port"]], 0, 0],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0, 0],
                                                    ['sys-void', munmap, tc, 131072],
                                                    ['sys-void', close, fd],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0, 0],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ]
                                        ],
                                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0, 2],
                                        [ret, [true]]
                                    ],
                                    [
                                        android,
                                        [
                                            'let',
                                            [
                                                [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                                            ],
                                            [
                                                'if',
                                                ['==', tc, 0],
                                                [
                                                    progn,
                                                    ['sys-void', close, fd],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0, 0],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0, ni],
                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_port"]], 0, bport],
                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, fd],
                                            [
                                                'if',
                                                ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_node_accept_loop"], fd, tc, tid_out], 0],
                                                [
                                                    progn,
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_port"]], 0, 0],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0, 0],
                                                    ['sys-void', munmap, tc, 131072],
                                                    ['sys-void', close, fd],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0, 0],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ]
                                        ],
                                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0, 2],
                                        [ret, [true]]
                                    ],
                                    [
                                        portable,
                                        [
                                            'let',
                                            [[stk, i64, [sys, mmap, 0, 2097152, 3, 34, -1, 0]]],
                                            [
                                                'if',
                                                ['or', ['<=', stk, 0], ['u>', stk, -4096]],
                                                [
                                                    progn,
                                                    ['sys-void', close, fd],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0, 0],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            ['sys-void', mprotect, stk, 4096, 0],
                                            [
                                                'let',
                                                [[tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, ['+', stk, 131072], 0, 0, 0]]],
                                                [
                                                    'if',
                                                    ['==', tc, 0],
                                                    [
                                                        progn,
                                                        ['sys-void', munmap, stk, 2097152],
                                                        ['sys-void', close, fd],
                                                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0, 0],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                        [ret, [nil]]
                                                    ]
                                                ],
                                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0, ni],
                                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_port"]], 0, bport],
                                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, fd],
                                                [
                                                    'let',
                                                    [
                                                        [
                                                            tid,
                                                            i64,
                                                            [call, "rt_clone_thread", ['sym-addr', "rt_acr_node_accept_loop"], fd, ['+', stk, 2097136], tc]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['<', tid, 0],
                                                        [
                                                            progn,
                                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_port"]], 0, 0],
                                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0, 0],
                                                            ['sys-void', munmap, tc, 131072],
                                                            ['sys-void', munmap, stk, 2097152],
                                                            ['sys-void', close, fd],
                                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0, 0],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                            [ret, [nil]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_node_listen_claimed"]], 0, 2],
                                        [ret, [true]]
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
            "rt_acr_node_connect",
            [[node_id, val], [host, val], [port, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[wn, i64, ['val->i64', node_id]], [wh, i64, ['val->i64', host]], [wp, i64, ['val->i64', port]]],
                [
                    'if',
                    ['or', ['!=', ['and', wn, 7], 0], ['!=', ['and', wp, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', wh, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[ni, i64, [sar, wn, 3]], [pi, i64, [sar, wp, 3]]],
                    [
                        'if',
                        ['or', ['==', ni, 0], ['==', ni, 4294967295]],
                        [progn, ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_id0"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['or', ['<', ni, 0], ['u>', ni, 4294967295], ['<', pi, 1], ['>', pi, 65535]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let-mv',
                        [[ck_p, i64], [ck_l, i64]],
                        [call, "rt_w2p_cookie_get"],
                        [
                            'if',
                            ['==', ck_p, 0],
                            [progn, ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_cookie"]], [ret, [nil]]]
                        ]
                    ],
                    ['call-void', "rt_w2p_enter_multicore"],
                    ['call-void', "rt_acr_ensure_sched"],
                    ['call-void', "rt_acr_reactor_ensure"],
                    [
                        'let*',
                        [
                            [ho, i64, ['-', ['val->i64', host], 2]],
                            [hlen, i64, [load, i64, ['i64->ptr', ho], 8]],
                            [ip, i64, [call, "rt_w2p_parse_ipv4", ['+', ho, 16], hlen]]
                        ],
                        [
                            'if',
                            ['<', ip, 0],
                            [progn, ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_host"]], [ret, [nil]]]
                        ],
                        [
                            'let',
                            [[fd, i64, [sys, socket, 2, 526337, 0]]],
                            [
                                'if',
                                ['<', fd, 0],
                                [progn, ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_net_err"]], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[hrc, i64, [call, "rt_acr_node_dial", fd, ip, pi]]],
                                [
                                    'if',
                                    ['!=', hrc, 1],
                                    [
                                        progn,
                                        ['sys-void', close, fd],
                                        [
                                            'let',
                                            [[emsg, val, [data, "acr_d_node_msg_auth"]]],
                                            ['if', ['==', hrc, 2], ['set!', emsg, [data, "acr_d_node_msg_nc_cap"]]],
                                            ['if', ['==', hrc, 3], ['set!', emsg, [data, "acr_d_node_msg_nc_to"]]],
                                            ['if', ['==', hrc, 4], ['set!', emsg, [data, "acr_d_node_msg_nc_sh"]]],
                                            ['if', ['==', hrc, 5], ['set!', emsg, [data, "acr_d_node_msg_nc_rst"]]],
                                            ['if', ['==', hrc, 6], ['set!', emsg, [data, "acr_d_node_msg_nc_conn"]]],
                                            ['call-void', "rt_fatal_str", emsg]
                                        ],
                                        [ret, [nil]]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[peer, i64, [call, "rt_acr_node_peer_get", ni]]],
                                ['if', ['==', peer, 0], [progn, ['sys-void', close, fd], ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                                ['call-void', "rt_w2p_reap_dead_threads"],
                                [
                                    impl,
                                    [
                                        apple,
                                        [
                                            'let',
                                            [[ctx, i64, [call, "rt_acr_conn_alloc"]]],
                                            [
                                                'if',
                                                ['==', ctx, 0],
                                                [
                                                    progn,
                                                    ['sys-void', close, fd],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [
                                                    [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                    [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', tc, 0],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_acr_conn_release", ctx],
                                                        ['sys-void', close, fd],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                        [ret, [nil]]
                                                    ]
                                                ],
                                                [store, i64, ['i64->ptr', tc], 584, 0],
                                                [store, i64, ['i64->ptr', tc], 592, 0],
                                                [
                                                    'let',
                                                    [[now, i64, [call, "rt_w1s_now_ns"]]],
                                                    [
                                                        'if',
                                                        ['or', ['<', now, 0], ['!=', [call, "rt_acr_node_lock_peer", peer, ['+', now, 10000000000]], 0]],
                                                        [
                                                            progn,
                                                            ['call-void', "rt_acr_conn_release", ctx],
                                                            ['sys-void', munmap, tc, 131072],
                                                            ['sys-void', close, fd],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_net_err"]],
                                                            [ret, [nil]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'let*',
                                                    [
                                                        [old_fd, i64, ['load-acq', i64, ['i64->ptr', peer], 8]],
                                                        [old_gen, i64, ['load-acq', i64, ['i64->ptr', peer], 32]],
                                                        [new_gen, i64, ['+', old_gen, 1]]
                                                    ],
                                                    [store, i64, ['i64->ptr', ctx], 0, fd],
                                                    [store, i64, ['i64->ptr', ctx], 8, peer],
                                                    [store, i64, ['i64->ptr', ctx], 24, ni],
                                                    [store, i64, ['i64->ptr', ctx], 32, new_gen],
                                                    ['store-rel', i64, ['i64->ptr', peer], 32, new_gen],
                                                    ['store-rel', i64, ['i64->ptr', peer], 8, fd],
                                                    [
                                                        'if',
                                                        ['>=', old_fd, 0],
                                                        [progn, ['call-void', "rt_acr_reactor_del_fd", old_fd, 0], ['sys-void', shutdown, old_fd, 2]]
                                                    ],
                                                    ['call-void', "rt_spin_unlock", ['+', peer, 16]],
                                                    ['if', ['>=', old_fd, 0], ['call-void', "rt_acr_rmon_flush_node_gen", ni, old_gen]],
                                                    [
                                                        'if',
                                                        ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_peer_watch_loop"], ctx, tc, tid_out], 0],
                                                        [
                                                            progn,
                                                            [
                                                                'let',
                                                                [[now2, i64, [call, "rt_w1s_now_ns"]]],
                                                                [
                                                                    'if',
                                                                    ['and', ['>=', now2, 0], ['==', [call, "rt_acr_node_lock_peer", peer, ['+', now2, 2000000000]], 0]],
                                                                    [
                                                                        progn,
                                                                        [
                                                                            'if',
                                                                            [
                                                                                'and',
                                                                                ['==', ['load-acq', i64, ['i64->ptr', peer], 8], fd],
                                                                                ['==', ['load-acq', i64, ['i64->ptr', peer], 32], new_gen]
                                                                            ],
                                                                            [
                                                                                progn,
                                                                                ['store-rel', i64, ['i64->ptr', peer], 8, -1],
                                                                                ['call-void', "rt_acr_reactor_del_fd", fd, 0]
                                                                            ]
                                                                        ],
                                                                        ['call-void', "rt_spin_unlock", ['+', peer, 16]]
                                                                    ]
                                                                ]
                                                            ],
                                                            ['call-void', "rt_acr_conn_release", ctx],
                                                            ['sys-void', munmap, tc, 131072],
                                                            ['sys-void', close, fd],
                                                            ['call-void', "rt_acr_rmon_flush_node_gen", ni, new_gen],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                            [ret, [nil]]
                                                        ]
                                                    ]
                                                ],
                                                [ret, [true]]
                                            ]
                                        ]
                                    ],
                                    [
                                        android,
                                        [
                                            'let',
                                            [[ctx, i64, [call, "rt_acr_conn_alloc"]]],
                                            [
                                                'if',
                                                ['==', ctx, 0],
                                                [
                                                    progn,
                                                    ['sys-void', close, fd],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [
                                                    [tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                    [tid_out, i64, ['ptr->i64', [alloca, 8]]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', tc, 0],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_acr_conn_release", ctx],
                                                        ['sys-void', close, fd],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                        [ret, [nil]]
                                                    ]
                                                ],
                                                [store, i64, ['i64->ptr', tc], 584, 0],
                                                [store, i64, ['i64->ptr', tc], 592, 0],
                                                [
                                                    'let',
                                                    [[now, i64, [call, "rt_w1s_now_ns"]]],
                                                    [
                                                        'if',
                                                        ['or', ['<', now, 0], ['!=', [call, "rt_acr_node_lock_peer", peer, ['+', now, 10000000000]], 0]],
                                                        [
                                                            progn,
                                                            ['call-void', "rt_acr_conn_release", ctx],
                                                            ['sys-void', munmap, tc, 131072],
                                                            ['sys-void', close, fd],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_net_err"]],
                                                            [ret, [nil]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'let*',
                                                    [
                                                        [old_fd, i64, ['load-acq', i64, ['i64->ptr', peer], 8]],
                                                        [old_gen, i64, ['load-acq', i64, ['i64->ptr', peer], 32]],
                                                        [new_gen, i64, ['+', old_gen, 1]]
                                                    ],
                                                    [store, i64, ['i64->ptr', ctx], 0, fd],
                                                    [store, i64, ['i64->ptr', ctx], 8, peer],
                                                    [store, i64, ['i64->ptr', ctx], 24, ni],
                                                    [store, i64, ['i64->ptr', ctx], 32, new_gen],
                                                    ['store-rel', i64, ['i64->ptr', peer], 32, new_gen],
                                                    ['store-rel', i64, ['i64->ptr', peer], 8, fd],
                                                    [
                                                        'if',
                                                        ['>=', old_fd, 0],
                                                        [progn, ['call-void', "rt_acr_reactor_del_fd", old_fd, 0], ['sys-void', shutdown, old_fd, 2]]
                                                    ],
                                                    ['call-void', "rt_spin_unlock", ['+', peer, 16]],
                                                    ['if', ['>=', old_fd, 0], ['call-void', "rt_acr_rmon_flush_node_gen", ni, old_gen]],
                                                    [
                                                        'if',
                                                        ['<', [call, "rt_pal_thread_spawn_tc", ['sym-addr', "rt_acr_peer_watch_loop"], ctx, tc, tid_out], 0],
                                                        [
                                                            progn,
                                                            [
                                                                'let',
                                                                [[now2, i64, [call, "rt_w1s_now_ns"]]],
                                                                [
                                                                    'if',
                                                                    ['and', ['>=', now2, 0], ['==', [call, "rt_acr_node_lock_peer", peer, ['+', now2, 2000000000]], 0]],
                                                                    [
                                                                        progn,
                                                                        [
                                                                            'if',
                                                                            [
                                                                                'and',
                                                                                ['==', ['load-acq', i64, ['i64->ptr', peer], 8], fd],
                                                                                ['==', ['load-acq', i64, ['i64->ptr', peer], 32], new_gen]
                                                                            ],
                                                                            [
                                                                                progn,
                                                                                ['store-rel', i64, ['i64->ptr', peer], 8, -1],
                                                                                ['call-void', "rt_acr_reactor_del_fd", fd, 0]
                                                                            ]
                                                                        ],
                                                                        ['call-void', "rt_spin_unlock", ['+', peer, 16]]
                                                                    ]
                                                                ]
                                                            ],
                                                            ['call-void', "rt_acr_conn_release", ctx],
                                                            ['sys-void', munmap, tc, 131072],
                                                            ['sys-void', close, fd],
                                                            ['call-void', "rt_acr_rmon_flush_node_gen", ni, new_gen],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                            [ret, [nil]]
                                                        ]
                                                    ]
                                                ],
                                                [ret, [true]]
                                            ]
                                        ]
                                    ],
                                    [
                                        portable,
                                        [
                                            'let',
                                            [[ctx, i64, [call, "rt_acr_conn_alloc"]], [stk, i64, [sys, mmap, 0, 524288, 3, 34, -1, 0]]],
                                            [
                                                'if',
                                                ['or', ['==', ctx, 0], ['<=', stk, 0], ['u>', stk, -4096]],
                                                [
                                                    progn,
                                                    ['if', ['!=', ctx, 0], ['call-void', "rt_acr_conn_release", ctx]],
                                                    ['if', ['and', ['>', stk, 0], ['u<=', stk, -4096]], ['sys-void', munmap, stk, 524288]],
                                                    ['sys-void', close, fd],
                                                    ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            ['sys-void', mprotect, stk, 4096, 0],
                                            [
                                                'let',
                                                [[tc, i64, [call, "rt_w2p_alloc_thread_tc", 0, 3, 0, ['+', stk, 65536], 0, 0, 0]]],
                                                [
                                                    'if',
                                                    ['==', tc, 0],
                                                    [
                                                        progn,
                                                        ['call-void', "rt_acr_conn_release", ctx],
                                                        ['sys-void', munmap, stk, 524288],
                                                        ['sys-void', close, fd],
                                                        ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                        [ret, [nil]]
                                                    ]
                                                ],
                                                [store, i64, ['i64->ptr', tc], 584, stk],
                                                [store, i64, ['i64->ptr', tc], 592, 524288],
                                                [
                                                    'let',
                                                    [[now, i64, [call, "rt_w1s_now_ns"]]],
                                                    [
                                                        'if',
                                                        ['or', ['<', now, 0], ['!=', [call, "rt_acr_node_lock_peer", peer, ['+', now, 10000000000]], 0]],
                                                        [
                                                            progn,
                                                            ['call-void', "rt_acr_conn_release", ctx],
                                                            ['sys-void', munmap, tc, 131072],
                                                            ['sys-void', munmap, stk, 524288],
                                                            ['sys-void', close, fd],
                                                            ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_net_err"]],
                                                            [ret, [nil]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'let*',
                                                    [
                                                        [old_fd, i64, ['load-acq', i64, ['i64->ptr', peer], 8]],
                                                        [old_gen, i64, ['load-acq', i64, ['i64->ptr', peer], 32]],
                                                        [new_gen, i64, ['+', old_gen, 1]]
                                                    ],
                                                    [store, i64, ['i64->ptr', ctx], 0, fd],
                                                    [store, i64, ['i64->ptr', ctx], 8, peer],
                                                    [store, i64, ['i64->ptr', ctx], 24, ni],
                                                    [store, i64, ['i64->ptr', ctx], 32, new_gen],
                                                    ['store-rel', i64, ['i64->ptr', peer], 32, new_gen],
                                                    ['store-rel', i64, ['i64->ptr', peer], 8, fd],
                                                    [
                                                        'if',
                                                        ['>=', old_fd, 0],
                                                        [progn, ['call-void', "rt_acr_reactor_del_fd", old_fd, 0], ['sys-void', shutdown, old_fd, 2]]
                                                    ],
                                                    ['call-void', "rt_spin_unlock", ['+', peer, 16]],
                                                    ['if', ['>=', old_fd, 0], ['call-void', "rt_acr_rmon_flush_node_gen", ni, old_gen]],
                                                    [
                                                        'let',
                                                        [
                                                            [
                                                                tid,
                                                                i64,
                                                                [call, "rt_clone_thread", ['sym-addr', "rt_acr_peer_watch_loop"], ctx, ['+', stk, 524272], tc]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['<', tid, 0],
                                                            [
                                                                progn,
                                                                [
                                                                    'let',
                                                                    [[now2, i64, [call, "rt_w1s_now_ns"]]],
                                                                    [
                                                                        'if',
                                                                        ['and', ['>=', now2, 0], ['==', [call, "rt_acr_node_lock_peer", peer, ['+', now2, 2000000000]], 0]],
                                                                        [
                                                                            progn,
                                                                            [
                                                                                'if',
                                                                                [
                                                                                    'and',
                                                                                    ['==', ['load-acq', i64, ['i64->ptr', peer], 8], fd],
                                                                                    ['==', ['load-acq', i64, ['i64->ptr', peer], 32], new_gen]
                                                                                ],
                                                                                [
                                                                                    progn,
                                                                                    ['store-rel', i64, ['i64->ptr', peer], 8, -1],
                                                                                    ['call-void', "rt_acr_reactor_del_fd", fd, 0]
                                                                                ]
                                                                            ],
                                                                            ['call-void', "rt_spin_unlock", ['+', peer, 16]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                ['call-void', "rt_acr_conn_release", ctx],
                                                                ['sys-void', munmap, tc, 131072],
                                                                ['sys-void', munmap, stk, 524288],
                                                                ['sys-void', close, fd],
                                                                ['call-void', "rt_acr_rmon_flush_node_gen", ni, new_gen],
                                                                ['call-void', "rt_fatal_str", [data, "acr_d_node_msg_clone_err"]],
                                                                [ret, [nil]]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [ret, [true]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Return Alien-S v2 routines that replace the Linux epoll/eventfd/socket ASM stubs on Apple targets.
% local
xa_acr_reactor_apple_routines() ->
    [
        [
            routine,
            "rt_acr_kqueue_pack_ev",
            [[kev_ptr, i64], [ident, i64], [filter, i64], [flags, i64], [fflags, i64], [udata, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[kp, ptr, ['i64->ptr', kev_ptr]]],
                [store, i64, kp, 0, ident],
                [store, i16, kp, 8, [trunc, i16, filter]],
                [store, i16, kp, 10, [trunc, i16, flags]],
                [store, i32, kp, 12, [trunc, i32, fflags]],
                [store, i64, kp, 16, 0],
                [store, i64, kp, 24, udata]
            ]
        ],
        [
            routine,
            "rt_acr_kqueue_apply",
            [[kq, i64], [kevs, i64], [nch, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ts, i64, ['ptr->i64', [alloca, 16]]], [rc, i64, 0], [i, i64, 0]],
                [store, i64, ['i64->ptr', ts], 0, 0],
                [store, i64, ['i64->ptr', ts], 8, 0],
                [
                    while,
                    ['==', 1, 1],
                    ['set!', rc, [sext, i64, [trunc, i32, ['call-ext-raw', "kevent", 0, kq, kevs, nch, kevs, nch, ts]]]],
                    ['if', ['>=', rc, 0], [break]],
                    ['let', [[e, i64, [call, "rt_pal_neg_errno"]]], ['if', ['!=', e, -4], [ret, e]]]
                ],
                [
                    while,
                    ['<', i, rc],
                    [
                        'let*',
                        [
                            [kp, i64, ['+', kevs, [shl, i, 5]]],
                            [kfl, i64, ['and', [zext, i64, [load, i16, ['i64->ptr', kp], 10]], 65535]],
                            [err, i64, [load, i64, ['i64->ptr', kp], 16]]
                        ],
                        [
                            'if',
                            ['and', ['!=', ['and', kfl, 16384], 0], ['and', ['!=', err, 0], ['!=', err, 2]]],
                            [ret, ['-', 0, [call, "rt_pal_map_os_errno", err]]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_arm_fd",
            [[kq, i64], [fd, i64], [mask, i64], [udata, i64], [persist, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[kevs, i64, ['ptr->i64', [alloca, 128]]], [rfl, i64, 66], [wfl, i64, 66]],
                [
                    'if',
                    ['!=', persist, 0],
                    [progn, ['set!', rfl, 97], ['set!', wfl, 97]],
                    [
                        progn,
                        ['if', ['!=', ['and', mask, 1], 0], ['set!', rfl, 81]],
                        ['if', ['!=', ['and', mask, 4], 0], ['set!', wfl, 81]]
                    ]
                ],
                ['call-void', "rt_acr_kqueue_pack_ev", kevs, fd, -1, 66, 0, 0],
                ['call-void', "rt_acr_kqueue_pack_ev", ['+', kevs, 32], fd, -2, 66, 0, 0],
                ['call-void', "rt_acr_kqueue_pack_ev", ['+', kevs, 64], fd, -1, rfl, 0, udata],
                ['call-void', "rt_acr_kqueue_pack_ev", ['+', kevs, 96], fd, -2, wfl, 0, udata],
                [ret, [call, "rt_acr_kqueue_apply", kq, kevs, 4]]
            ]
        ],
        [
            routine,
            "rt_acr_kqueue_del_fd",
            [[kq, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[kevs, i64, ['ptr->i64', [alloca, 64]]]],
                ['call-void', "rt_acr_kqueue_pack_ev", kevs, fd, -1, 66, 0, 0],
                ['call-void', "rt_acr_kqueue_pack_ev", ['+', kevs, 32], fd, -2, 66, 0, 0],
                ['call-void', "rt_acr_kqueue_apply", kq, kevs, 2],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_kqueue_wake",
            [[kq, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[kev, i64, ['ptr->i64', [alloca, 32]]]],
                ['call-void', "rt_acr_kqueue_pack_ev", kev, 1, -10, 0, 16777216, 0],
                [
                    while,
                    ['<', [sext, i64, [trunc, i32, ['call-ext-raw', "kevent", 0, kq, kev, 1, 0, 0, 0]]], 0],
                    ['if', ['!=', [call, "rt_pal_neg_errno"], -4], [break]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_sys_epoll_create1",
            [[flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[kq, i64, -1], [kev, i64, ['ptr->i64', [alloca, 32]]]],
                [
                    while,
                    ['==', 1, 1],
                    ['set!', kq, [sext, i64, [trunc, i32, ['call-ext-raw', "kqueue", 0]]]],
                    ['if', ['>=', kq, 0], [break]],
                    ['let', [[e, i64, [call, "rt_pal_neg_errno"]]], ['if', ['!=', e, -4], [ret, e]]]
                ],
                ['call-void', "rt_pal_fcntl_cloexec", kq],
                ['call-void', "rt_acr_kqueue_pack_ev", kev, 1, -10, 33, 0, 0],
                [
                    while,
                    ['<', [sext, i64, [trunc, i32, ['call-ext-raw', "kevent", 0, kq, kev, 1, 0, 0, 0]]], 0],
                    [
                        'let',
                        [[e, i64, [call, "rt_pal_neg_errno"]]],
                        ['if', ['!=', e, -4], [progn, ['sys-void', close, kq], [ret, e]]]
                    ]
                ],
                [ret, kq]
            ]
        ],
        [
            routine,
            "rt_acr_sys_epoll_ctl",
            [[kq, i64], [op, i64], [fd, i64], [ev, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', op, 2], [tailcall, "rt_acr_kqueue_del_fd", kq, fd]],
            [
                'let*',
                [
                    [em, i64, ['and', [zext, i64, [load, i32, ['i64->ptr', ev], 0]], 4294967295]],
                    [dat, i64, [load, i64, ['i64->ptr', ['+', ev, ['if', ['==', ['arch-id'], 0], 4, 8]]], 0]]
                ],
                [
                    tailcall,
                    "rt_acr_reactor_arm_fd",
                    kq,
                    fd,
                    em,
                    dat,
                    ['if', ['!=', ['and', em, 2147483648], 0], 1, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_sys_epoll_pwait",
            [[kq, i64], [buf, i64], [maxev, i64], [tmo, i64], [sm, i64], [ssz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [ts, ptr, [alloca, 16]],
                    [one, ptr, [alloca, 32]],
                    [ts_i, i64, 0],
                    [nk, i64, [shr, maxev, 1]],
                    [kbuf, i64, buf],
                    [stride, i64, ['if', ['==', ['arch-id'], 0], 12, 16]],
                    [n, i64, 0],
                    [i, i64, 0],
                    [o, i64, 0]
                ],
                ['if', ['<', maxev, 1], [ret, -22]],
                [
                    'if',
                    ['>=', tmo, 0],
                    [
                        progn,
                        [store, i64, ts, 0, [sdiv, tmo, 1000]],
                        [store, i64, ts, 8, ['*', [srem, tmo, 1000], 1000000]],
                        ['set!', ts_i, ['ptr->i64', ts]]
                    ]
                ],
                ['if', ['<', nk, 1], [progn, ['set!', nk, 1], ['set!', kbuf, ['ptr->i64', one]]]],
                ['set!', n, [sext, i64, [trunc, i32, ['call-ext-raw', "kevent", 0, kq, 0, 0, kbuf, nk, ts_i]]]],
                ['if', ['<', n, 0], [tailcall, "rt_pal_neg_errno"]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [kp, i64, ['+', kbuf, [shl, i, 5]]],
                            [filt, i64, [sext, i64, [load, i16, ['i64->ptr', kp], 8]]],
                            [kfl, i64, ['and', [zext, i64, [load, i16, ['i64->ptr', kp], 10]], 65535]],
                            [kff, i64, [zext, i64, [load, i32, ['i64->ptr', kp], 12]]],
                            [ud, i64, [load, i64, ['i64->ptr', kp], 24]],
                            [rev, i64, 0]
                        ],
                        [
                            'if',
                            ['!=', filt, -10],
                            [
                                progn,
                                [
                                    'if',
                                    ['==', filt, -1],
                                    [progn, ['set!', rev, 1], ['if', ['!=', ['and', kfl, 32768], 0], ['set!', rev, ['or', rev, 16]]]]
                                ],
                                [
                                    'if',
                                    ['==', filt, -2],
                                    [
                                        progn,
                                        ['set!', rev, 4],
                                        ['if', ['and', ['!=', ['and', kfl, 32768], 0], ['!=', kff, 0]], ['set!', rev, ['or', rev, 8]]]
                                    ]
                                ],
                                ['if', ['!=', ['and', kfl, 16384], 0], ['set!', rev, ['or', rev, 8]]],
                                ['call-void', "rt_acr_reactor_pack_ev", ['+', buf, ['*', o, stride]], rev, ud],
                                ['set!', o, ['+', o, 1]]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, o]
            ]
        ],
        [
            routine,
            "rt_acr_sys_epoll_pwait2",
            [[kq, i64], [buf, i64], [maxev, i64], [ts, i64], [sm, i64], [ssz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_acr_sys_getsockname",
            [[fd, i64], [sa, i64], [alen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_getsockname", fd, sa, alen]
        ],
        [
            routine,
            "rt_acr_sys_sendmsg",
            [[fd, i64], [mh, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_sendmsg", fd, mh, flags]
        ],
        [
            routine,
            "rt_acr_sys_sendfile",
            [[fd, i64], [ffd, i64], [offp, i64], [count, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[lenp, ptr, [alloca, 8]], [off, i64, [load, i64, ['i64->ptr', offp], 0]]],
                [store, i64, lenp, 0, count],
                [
                    'let*',
                    [
                        [
                            rc,
                            i64,
                            [sext, i64, [trunc, i32, ['call-ext-raw', "sendfile", 0, ffd, fd, off, ['ptr->i64', lenp], 0, 0]]]
                        ],
                        [sent, i64, [load, i64, lenp, 0]]
                    ],
                    ['if', ['>', sent, 0], [progn, [store, i64, ['i64->ptr', offp], 0, ['+', off, sent]], [ret, sent]]],
                    ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_sys_splice",
            [[fi, i64], [oi, i64], [fo, i64], [oo, i64], [n, i64], [fl, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_acr_sys_io_uring_setup",
            [[entries, i64], [params, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_acr_sys_io_uring_enter",
            [[rfd, i64], [sub, i64], [minc, i64], [fl, i64], [sig, i64], [ssz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_acr_sys_io_uring_register",
            [[rfd, i64], [op, i64], [arg, i64], [nargs, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ]
    ].

%% Return the signature allowlist for xa-acr-reactor-apple-routines (Apple manifests only).
xa_acr_reactor_apple_expected_sigs() ->
    [
        ["rt_acr_kqueue_pack_ev", ["i64", "i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_kqueue_apply", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_arm_fd", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_kqueue_del_fd", ["i64", "i64"], ["i64"]],
        ["rt_acr_kqueue_wake", ["i64"], nil],
        ["rt_acr_sys_epoll_create1", ["i64"], ["i64"]],
        ["rt_acr_sys_epoll_ctl", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_epoll_pwait", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_epoll_pwait2", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_getsockname", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_sendmsg", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_sendfile", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_splice", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_io_uring_setup", ["i64", "i64"], ["i64"]],
        ["rt_acr_sys_io_uring_enter", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_io_uring_register", ["i64", "i64", "i64", "i64"], ["i64"]]
    ].

%% Return the Apple-only reactor forms (kqueue shims) for target descriptor td, or nil for non-Apple targets.
xa_acr_reactor_apple_forms_for(Td) ->
    case ((is_list(Td) andalso Td =/= []) andalso al_truthy(xa_tgt_apple_p(Td))) of
        true -> xa_acr_reactor_apple_routines();
        false -> nil
    end.

%% Return the Apple-only reactor signatures for target descriptor td, or nil for non-Apple targets.
xa_acr_reactor_apple_sigs_for(Td) ->
    case ((is_list(Td) andalso Td =/= []) andalso al_truthy(xa_tgt_apple_p(Td))) of
        true -> xa_acr_reactor_apple_expected_sigs();
        false -> nil
    end.

%% Return the complete list of trusted Alien-S v2 forms for the ACR epoll reactor module.
xa_acr_reactor_forms() ->
    xa_acr_reactor_concat(
        [
            xa_acr_reactor_data_forms(),
            xa_acr_reactor_uring_routines(),
            xa_acr_reactor_close_routines(),
            xa_acr_reactor_core_routines(),
            xa_acr_reactor_wait_routines(),
            xa_acr_reactor_unix_routines(),
            xa_acr_reactor_tcp_routines(),
            xa_acr_reactor_v6_udp_routines(),
            xa_acr_reactor_node_data_forms(),
            xa_acr_reactor_node_routines()
        ]
    ).

%% Return the exact signature allowlist matching every (routine ...) in xa-acr-reactor-forms.
xa_acr_reactor_expected_sigs() ->
    [
        ["rt_acr_uring_probe_multi", nil, ["i64"]],
        ["rt_acr_uring_choose_mode", nil, ["i64"]],
        ["rt_acr_uring_probe_mode", ["i64"], ["i64"]],
        ["rt_acr_uring_enable_locked", ["i64"], ["i64"]],
        ["rt_acr_uring_enter", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_clear_queue", ["i64"], nil],
        ["rt_acr_uring_enqueue_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_submit_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_drain_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_close_sync", ["i64", "i64", "i64"], nil],
        ["rt_acr_uring_await_ack", ["i64", "i64", "i64"], nil],
        ["rt_acr_uring_local_p", ["i64"], ["i64"]],
        ["rt_acr_uring_kick", ["i64"], nil],
        ["rt_acr_reactor_evfd_drain", ["i64"], nil],
        ["rt_acr_uring_put_locked", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_pending", ["i64"], ["i64"]],
        ["rt_acr_uring_flush_locked", ["i64"], ["i64"]],
        ["rt_acr_uring_unwatch_locked", ["i64", "i64"], nil],
        ["rt_acr_uring_forget_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_cancel_token_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_watch_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_refresh_locked", ["i64", "i64", "i64", "i64"], nil],
        ["rt_acr_uring_writer_left_locked", ["i64", "i64"], nil],
        ["rt_acr_uring_migrate_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_retire", ["i64"], nil],
        ["rt_acr_uring_harvest_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_bridge_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_cq_ready", ["i64"], ["i64"]],
        ["rt_acr_uring_needs_enter", ["i64"], ["i64"]],
        ["rt_acr_uring_wait", ["i64", "i64"], nil],
        ["rt_acr_uring_spin", ["i64", "i64"], nil],
        ["rt_acr_uring_peer_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_inline_poll", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_cache_edge_locked", ["i64", "i64", "i64"], nil],
        ["rt_acr_uring_dispose", ["i64"], nil],
        ["rt_acr_uring_open", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_init_shards", ["i64", "i64"], nil],
        ["rt_acr_uring_queue_locked", ["i64", "i64"], nil],
        ["rt_acr_uring_cancel_locked", ["i64", "i64", "i64"], nil],
        ["rt_acr_uring_cancel_slot", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_cancel_done", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_sqe", ["i64", "i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_uring_find_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_uring_token_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_expire_locked", ["i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_reactor_dispatch_locked", ["i64", "i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_uring_stage_locked", ["i64", "i64", "i64", "i64", "i64"], ["i64", "i64", "i64"]],
        ["rt_acr_uring_fail", ["i64", "i64"], nil],
        ["rt_acr_uring_entry", ["i64"], nil],
        ["rt_acr_uring_shards", nil, ["i64"]],
        ["rt_acr_uring_test_stat", ["i64"], ["i64"]],
        ["rt_acr_reactor_shard_ptr", ["i64"], ["i64"]],
        ["rt_acr_reactor_default_shard", ["i64"], ["i64"]],
        ["rt_acr_reactor_timeout_ns", ["i64", "i64"], ["i64"]],
        ["rt_acr_reactor_epoll_wait", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_publish_wait", ["i64", "i64", "i64", "i64"], nil],
        ["rt_acr_reactor_fdsh_ptr", ["i64"], ["i64"]],
        ["rt_acr_reactor_lock_home", ["i64"], ["i64"]],
        ["rt_acr_reactor_rehome", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_lock_route", ["i64", "i64"], ["i64"]],
        ["rt_acr_reactor_pack_ev", ["i64", "i64", "i64"], nil],
        ["rt_acr_reactor_fdwt_ptr", ["i64"], ["i64"]],
        ["rt_acr_reactor_heap_place", ["i64", "i64", "i64", "i64"], nil],
        ["rt_acr_reactor_heap_up", ["i64", "i64", "i64", "i64"], nil],
        ["rt_acr_reactor_heap_down", ["i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_reactor_heap_push", ["i64", "i64"], ["i64"]],
        ["rt_acr_reactor_heap_remove", ["i64", "i64"], nil],
        ["rt_acr_reactor_poll_shard_ex", ["i64", "i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_reactor_poll_shard", ["i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_reactor_steal_poll_peers", ["i64", "i64", "i64", "i64"], nil],
        ["rt_acr_reactor_peer_stalled", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_link_locked", ["i64", "i64"], nil],
        ["rt_acr_reactor_unlink_locked", ["i64", "i64"], nil],
        ["rt_acr_reactor_fd_iter", ["i64", "i64"], ["i64", "i64"]],
        ["rt_acr_reactor_rearm_or_del_locked", ["i64", "i64", "i64"], nil],
        ["rt_acr_reactor_fdst_ptr", ["i64"], ["i64"]],
        ["rt_acr_reactor_fd_et_locked", ["i64"], ["i64"]],
        ["rt_acr_reactor_wake_list", ["i64"], nil],
        ["rt_acr_reactor_del_fd", ["i64", "i64"], nil],
        ["rt_acr_reactor_cancel_where", ["i64", "i64", "i64"], nil],
        ["rt_acr_reactor_cancel_key", ["i64"], nil],
        ["rt_acr_reactor_cancel_key_fd", ["i64", "i64"], nil],
        ["rt_acr_reactor_cancel_actor", ["i64"], nil],
        ["rt_acr_reactor_expire", ["i64", "i64"], ["i64"]],
        ["rt_acr_reactor_dispatch", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_entry", ["i64"], nil],
        ["rt_acr_reactor_ensure", nil, nil],
        ["rt_acr_reactor_wait_fd_key", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_wait_fd_dl", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_wait_op", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_reactor_epoll_link_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_wait_impl", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_wait_fd_tok", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_wait_fd_rel", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_fdep_ptr", ["i64"], ["i64"]],
        ["rt_acr_tcp_fd_publish_stream", ["i64"], ["val"]],
        ["rt_acr_tcp_fd_publish_kind", ["i64", "i64"], ["val"]],
        ["rt_acr_reactor_wait_park", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_reactor_wait_fd", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_epoll_wait_fd", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_ux_lstat", ["i64", "i64"], ["i64"]],
        ["rt_acr_unix_listen", ["val"], ["val"]],
        ["rt_acr_unix_connect", ["val"], ["val"]],
        ["rt_acr_unix_accept", ["val"], ["val"]],
        ["rt_acr_ux_read_line_impl", ["val", "i64", "i64"], ["val"]],
        ["rt_acr_unix_read_line", ["val"], ["val"]],
        ["rt_acr_unix_read_line_bounded", ["val", "val", "val"], ["val"]],
        ["rt_acr_ux_write_impl", ["val", "val", "i64"], ["val"]],
        ["rt_acr_unix_write", ["val", "val"], ["val"]],
        ["rt_acr_unix_write_bounded", ["val", "val", "val"], ["val"]],
        ["rt_acr_unix_close", ["val"], ["val"]],
        ["rt_acr_tcp_fd_lock_ptr", ["i64"], ["i64"]],
        ["rt_acr_tcp_fd_publish", ["i64"], ["val"]],
        ["rt_acr_tcp_fd_slot_locked", ["i64"], ["i64"]],
        ["rt_acr_tcp_fd_live_p", ["i64"], ["i64"]],
        ["rt_acr_tcp_fd_get", ["i64"], ["i64"]],
        ["rt_acr_tcp_fd_take", ["i64"], ["i64"]],
        ["rt_acr_tcp_fd_put", ["i64"], nil],
        ["rt_acr_net_wait_dl", ["i64", "i64"], ["i64", "i64"]],
        ["rt_acr_connect_wait", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_monotonic_ns", ["val"], ["val"]],
        ["rt_acr_tcp_listen_publish", ["i64", "i64"], ["val"]],
        ["rt_acr_tcp_listen", ["val"], ["val"]],
        ["rt_acr_tcp_listen_reuseport", ["val"], ["val"]],
        ["rt_acr_tcp_accept", ["val", "val"], ["val"]],
        ["rt_acr_tcp_connect", ["val", "val", "val"], ["val"]],
        ["rt_acr_tcp_read", ["val", "val", "val"], ["val"]],
        ["rt_acr_tcp_write", ["val", "val", "val"], ["val"]],
        ["rt_acr_tcp_sendfile", ["val", "val", "val"], ["val"]],
        ["rt_acr_xfer_live", ["i64", "i64"], ["i64"]],
        ["rt_acr_xfer_deadline", ["i64"], ["i64"]],
        ["rt_acr_tcp_xfer", ["val", "val", "val", "i64"], ["val"]],
        ["rt_acr_tcp_file_open", ["i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_tcp_sendfile_impl", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_tcp_splice_impl", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_uring_probe", nil, ["i64"]],
        ["rt_acr_tcp_close", ["val"], ["val"]],
        ["rt_acr_parse_ipv6", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_fmt_ipv4", ["i64"], ["val"]],
        ["rt_acr_fmt_ipv6", ["i64"], ["val"]],
        ["rt_acr_tcp6_listen", ["val"], ["val"]],
        ["rt_acr_tcp6_listen_reuseport", ["val"], ["val"]],
        ["rt_acr_tcp6_connect", ["val", "val", "val"], ["val"]],
        ["rt_acr_udp_bind", ["val", "val"], ["val"]],
        ["rt_acr_udp_send_to", ["val", "val", "val", "val", "val"], ["val"]],
        ["rt_acr_udp_recv_from", ["val", "val", "val"], ["val"]],
        ["rt_acr_udp_close", ["val"], ["val"]],
        ["rt_acr_node_backoff", ["i64"], nil],
        ["rt_acr_node_lock_peer", ["i64", "i64"], ["i64"]],
        ["rt_acr_node_wait_dl", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_node_xfer", ["i64", "i64", "i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_node_client_hs", ["i64"], ["i64"]],
        ["rt_acr_node_dial", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_node_peer_get", ["i64"], ["i64"]],
        ["rt_acr_node_drop_fd_locked", ["i64", "i64"], nil],
        ["rt_acr_node_write_frame", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_node_send_remote", ["i64", "i64", "val"], ["val"]],
        ["rt_acr_node_send_mon_req", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_node_read_exact_dl", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_ctrl_write_exact", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_ctrl_alloc", nil, ["i64"]],
        ["rt_acr_ctrl_free", ["i64"], nil],
        ["rt_acr_ctrl_worker_entry", ["i64"], nil],
        ["rt_acr_ctrl_ensure", nil, nil],
        ["rt_acr_ctrl_submit", ["i64"], ["i64"]],
        ["rt_acr_node_send_down_async", ["i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_node_send_demon_async", ["i64", "i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_peer_watch_read_hdr", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_peer_watch_loop", ["i64"], nil],
        ["rt_acr_node_read_hdr", ["i64", "i64"], ["i64"]],
        ["rt_acr_node_conn_loop", ["i64"], nil],
        ["rt_acr_node_accept_loop", ["i64"], nil],
        ["rt_acr_node_listen", ["val", "val"], ["val"]],
        ["rt_acr_node_connect", ["val", "val", "val"], ["val"]]
    ].

%% Extend fn-lbl-map with first-class ACR non-blocking unix-*, and node-* builtin closure mappings.
xa_acr_reactor_bclo_fn_lbls(FnLblMap) ->
    _Th1 = FnLblMap,
    _Th2 = xa_sb_put("__acr_b_unix_listen", ["rt_acr_unix_listen", "rt_acr_clo_unix_listen", 1], _Th1),
    _Th3 = xa_sb_put("__acr_b_unix_connect", ["rt_acr_unix_connect", "rt_acr_clo_unix_connect", 1], _Th2),
    _Th4 = xa_sb_put("__acr_b_unix_accept", ["rt_acr_unix_accept", "rt_acr_clo_unix_accept", 1], _Th3),
    _Th5 = xa_sb_put("__acr_b_unix_read_line", ["rt_acr_unix_read_line", "rt_acr_clo_unix_read_line", 1], _Th4),
    _Th6 = xa_sb_put(
        "__acr_b_unix_read_line_bounded",
        ["rt_acr_unix_read_line_bounded", "rt_acr_clo_unix_read_line_bounded", 3],
        _Th5
    ),
    _Th7 = xa_sb_put("__acr_b_unix_write", ["rt_acr_unix_write", "rt_acr_clo_unix_write", 2], _Th6),
    _Th8 = xa_sb_put(
        "__acr_b_unix_write_bounded",
        ["rt_acr_unix_write_bounded", "rt_acr_clo_unix_write_bounded", 3],
        _Th7
    ),
    _Th9 = xa_sb_put("__acr_b_unix_close", ["rt_acr_unix_close", "rt_acr_clo_unix_close", 1], _Th8),
    _Th10 = xa_sb_put("__acr_b_node_listen", ["rt_acr_node_listen", "rt_acr_clo_node_listen", 2], _Th9),
    xa_sb_put("__acr_b_node_connect", ["rt_acr_node_connect", "rt_acr_clo_node_connect", 3], _Th10).

%% Construct the standalone reactor manifest for a target descriptor or name ("x86-64", "aarch64", a triple).
%% Raw Linux syscall stubs are emitted only for Linux-kernel targets; Apple gets the kqueue shims (zero svc).
xa_acr_reactor_manifest_for(Target) ->
    Td = case is_list(Target) of
        true -> xa_tgt_lookup(Target);
        false -> Target
    end,
    _Chk = case (Td =:= nil orelse Td =:= []) of
        true -> error(("acr-reactor: unsupported target: " ++ al_str(Target)));
        false -> true
    end,
    LinuxK = xa_tgt_linux_kernel_p(Td),
    Isa = xa_tgt_isa(Td),
    AsmIr = case (not al_truthy(LinuxK)) of
        true -> nil;
        false -> case (Isa =:= "x86-64") of
            true -> xa_acr_reactor_x64_asm_ir();
            false -> case (Isa =:= "aarch64") of
                true -> xa_acr_reactor_a64_asm_ir();
                false -> error(("acr-reactor: unsupported arch: " ++ al_str(Target)))
            end
        end
    end,
    xa_acr_mk_manifest(
        "xa_acr_reactor",
        xa_append_fast(xa_acr_reactor_forms(), xa_acr_reactor_apple_forms_for(Td)),
        xa_append_fast(xa_acr_reactor_expected_sigs(), xa_acr_reactor_apple_sigs_for(Td)),
        nil,
        AsmIr,
        case al_truthy(LinuxK) of
            true -> xa_acr_reactor_asm_roots();
            false -> nil
        end,
        xa_append_fast(xa_acr_reactor_data_ir(), xa_acr_uring_data_ir()),
        xa_append_fast(xa_acr_reactor_data_labels(), xa_acr_uring_data_labels()),
        xa_acr_reactor_reloc_targets()
    ).

%% Construct the default x86-64 standalone reactor manifest.
xa_acr_reactor_manifest() ->
    xa_acr_reactor_manifest_for("x86-64").

%% Collect label names defined by (lbl "name") forms in an AArch64 ASM IR list.
% local
xa_acr_reactor_a64_lbls(Insts, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                (al_car(Ins) =:= lbl) andalso
                al_pairp(al_cdr(Ins)) andalso
                is_list(al_nth(1, Ins))) of
                true -> xa_acr_reactor_a64_lbls(al_cdr(Insts), xa_sb_put(al_nth(1, Ins), true, Acc));
                false -> xa_acr_reactor_a64_lbls(al_cdr(Insts), Acc)
            end
    end.

%% Verify every ASM root label is present in lbls-map.
% local
xa_acr_reactor_check_lbls(Roots, LblsMap) ->
    case (Roots =:= nil orelse Roots =:= []) of
        true -> true;
        false -> case al_null(xa_sb_get(al_car(al_car(Roots)), LblsMap)) of
            true -> error(("acr-reactor-selftest: missing aarch64 ASM root: " ++ al_car(al_car(Roots))));
            false -> xa_acr_reactor_check_lbls(al_cdr(Roots), LblsMap)
        end
    end.

%% Add ACR core runtime routine return signatures needed when lowering acr-reactor standalone.
% local
xa_acr_reactor_rt_dep_sigs(Sigs) ->
    _Th1 = Sigs,
    _Th2 = xa_sb_put("rt_acr_current_actor", ["i64"], _Th1),
    _Th3 = xa_sb_put("rt_acr_park_wait_io", nil, _Th2),
    _Th4 = xa_sb_put("rt_acr_wake_from_io", nil, _Th3),
    _Th5 = xa_sb_put("rt_acr_desc_release", nil, _Th4),
    _Th6 = xa_sb_put("rt_acr_ctx_switch", nil, _Th5),
    _Th7 = xa_sb_put("rt_acr_finish_handoff", nil, _Th6),
    _Th8 = xa_sb_put("rt_acr_tbl_lookup", ["i64"], _Th7),
    _Th9 = xa_sb_put("rt_acr_deliver_msg", ["i64"], _Th8),
    _Th10 = xa_sb_put("rt_acr_ensure_sched", nil, _Th9),
    _Th11 = xa_sb_put("rt_acr_conn_alloc", ["i64"], _Th10),
    _Th12 = xa_sb_put("rt_acr_conn_close", nil, _Th11),
    _Th13 = xa_sb_put("rt_acr_conn_release", nil, _Th12),
    _Th14 = xa_sb_put("rt_acr_rmon_add", ["i64"], _Th13),
    _Th15 = xa_sb_put("rt_acr_rmon_handle_down", nil, _Th14),
    _Th16 = xa_sb_put("rt_acr_rmon_flush_node_gen", nil, _Th15),
    _Th17 = xa_sb_put("rt_acr_rwatch_attach", ["i64"], _Th16),
    _Th18 = xa_sb_put("rt_acr_rwatch_remove", nil, _Th17),
    _Th19 = xa_sb_put("rt_acr_rwatch_purge_conn", nil, _Th18),
    _Th20 = xa_sb_put("rt_w2p_tcl_reserve", ["i64"], _Th19),
    _Th21 = xa_sb_put("rt_w2p_cpend_claim", ["i64"], _Th20),
    _Th22 = xa_sb_put("rt_acr_parse_env_u64", ["i64"], _Th21),
    _Th23 = xa_sb_put("rt_acr_parse_sim_seed", ["i64"], _Th22),
    _Th24 = xa_sb_put("rt_acr_claim_worker_wake_ex", ["i64"], _Th23),
    _Th25 = xa_sb_put("rt_acr_signal_worker", nil, _Th24),
    _Th26 = xa_sb_put("rt_acr_signal_sleeping_peer", nil, _Th25),
    _Th27 = xa_sb_put("rt_acr_wake_batch_on_worker", ["i64"], _Th26),
    _Th28 = xa_sb_put("rt_acr_dio_stat_fd", ["i64"], _Th27),
    xa_sb_put("rt_acr_dio_detach_cstr", ["i64", "i64"], _Th28).

%% Verify reactor manifest validation, dual-arch (x86-64 & aarch64) Alien-S v2 lowering,
%% ASM root signatures, AArch64 ASM labels, bclo mappings, and privileged AIR verification.
xa_acr_selftest_reactor() ->
    ManX64 = xa_acr_reactor_manifest_for("x86-64"),
    ManA64 = xa_acr_reactor_manifest_for("aarch64"),
    Vr = xa_acr_validate_manifest(ManX64),
    case (not al_truthy(xa_acr_ok_p(Vr))) of
        true -> error(("acr-reactor-selftest: x64 manifest validation failed: " ++ al_cdr(Vr)));
        false ->
            Vv = al_cdr(Vr),
            OptData = al_nth(0, Vv),
            OptRforms = al_nth(1, Vv),
            OptSigs = al_nth(2, Vv),
            Bmap = xa_acr_reactor_bclo_fn_lbls(#{}),
            BUl = xa_sb_get("__acr_b_unix_listen", Bmap),
            BUc = xa_sb_get("__acr_b_unix_close", Bmap),
            A64Lbls = xa_acr_reactor_a64_lbls(xa_acr_man_extra_asm_ir(ManA64), #{}),
            _A64Ok = xa_acr_reactor_check_lbls(xa_acr_man_asm_roots(ManA64), A64Lbls),
            case (not ((al_cdr(BUl) =:= ["rt_acr_unix_listen", "rt_acr_clo_unix_listen", 1]) andalso
                (al_cdr(BUc) =:= ["rt_acr_unix_close", "rt_acr_clo_unix_close", 1]))) of
                true -> error("acr-reactor-selftest: bclo-fn-lbls mismatch");
                false ->
                    StockRaw = xa_air_rt_full_raw_and_lbl_map(),
                    MergedSigs = xa_acr_reactor_rt_dep_sigs(xa_acr_merge_map(OptSigs, al_nth(2, StockRaw))),
                    FnsX640 = xa_air_rt_lower_routines(OptRforms, "x86-64", MergedSigs),
                    FnsX64 = xa_air_l_fix_effects_opts(FnsX640, true),
                    _AsmX64 = xa_acr_check_asm_calls(FnsX64, xa_acr_man_asm_roots(ManX64)),
                    ModX64 = xa_air_mk_mod("xa_acr_reactor_x64", OptData, FnsX64, ["privileged"]),
                    VerX64 = xa_air_verify_mod_opts(ModX64, true),
                    FnsA640 = xa_air_rt_lower_routines(OptRforms, "aarch64", MergedSigs),
                    FnsA64 = xa_air_l_fix_effects_opts(FnsA640, true),
                    _AsmA64 = xa_acr_check_asm_calls(FnsA64, xa_acr_man_asm_roots(ManA64)),
                    ModA64 = xa_air_mk_mod("xa_acr_reactor_a64", OptData, FnsA64, ["privileged"]),
                    VerA64 = xa_air_verify_mod_opts(ModA64, true),
                    case al_null(al_nth(0, VerX64)) of
                        true -> error(("acr-reactor-selftest: x86-64 AIR verify failed: " ++ xa_be_x64_join_errs(al_nth(1, VerX64))));
                        false -> case al_null(al_nth(0, VerA64)) of
                            true -> error(("acr-reactor-selftest: aarch64 AIR verify failed: " ++ xa_be_x64_join_errs(al_nth(1, VerA64))));
                            false -> ("acr-reactor-selftest ok (" ++ al_str(xa_list_len(FnsX64)) ++ " routines, " ++ al_str(xa_list_len(xa_acr_man_asm_roots(ManX64))) ++ " dual-arch asm roots, " ++ al_str(xa_list_len(xa_acr_man_data_labels(ManX64))) ++ " data labels, x86-64+aarch64 AIR verified)")
                        end
                    end
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

