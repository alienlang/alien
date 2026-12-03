% [Alien pure view (erlang) | 16 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_dio_data_ir/0, xa_acr_dio_data_labels/0, xa_acr_dio_reloc_targets/0, xa_acr_dio_asm_ir/0, xa_acr_dio_asm_roots/0, xa_acr_dio_forms/0, xa_acr_dio_expected_sigs/0, xa_acr_dio_bclo_fn_lbls/1, xa_acr_dio_combined_manifest/0, xa_acr_selftest_dirty_io/0]).

%% Tail-recursively reverse-prepend elements of rxs onto acc.
% local
xa_acr_dio_rev_prepend(Rxs, Acc) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Acc;
        false -> xa_acr_dio_rev_prepend(al_cdr(Rxs), al_cons(al_car(Rxs), Acc))
    end.

%% Tail-recursively fold a list of form groups into a single reversed accumulator.
% local
xa_acr_dio_concat_rev(Groups, Acc) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> Acc;
        false -> xa_acr_dio_concat_rev(al_cdr(Groups), xa_acr_dio_rev_prepend(al_car(Groups), Acc))
    end.

%% Flatten a list of Alien-S v2 form groups preserving declaration order.
% local
xa_acr_dio_concat(Groups) ->
    lists:reverse(xa_acr_dio_concat_rev(Groups, nil)).

%% Emit forward normalized x86-64 .data IR for dirty I/O pool state and 8 FS closures.
xa_acr_dio_data_ir() ->
    lists:reverse(begin
    _Th1 = xa_asm(
        nil,
        align8(),
        label("acr_dio_inited"),
        quad_data(0),
        label("acr_dio_init_lock"),
        quad_data(0),
        label("acr_dio_nworkers"),
        quad_data(0),
        label("acr_dio_q_lock"),
        quad_data(0),
        label("acr_dio_q_head"),
        quad_data(0),
        label("acr_dio_q_tail"),
        quad_data(0),
        label("acr_dio_q_futex"),
        quad_data(0)
    ),
    _Th2 = xa_rt_data_bclo("rt_acr_clo_io_read_file", "rt_acr_io_read_file", 1, _Th1),
    _Th3 = xa_rt_data_bclo("rt_acr_clo_io_write_file", "rt_acr_io_write_file", 2, _Th2),
    _Th4 = xa_rt_data_bclo("rt_acr_clo_io_append_file", "rt_acr_io_append_file", 2, _Th3),
    _Th5 = xa_rt_data_bclo("rt_acr_clo_io_bytes_write_file", "rt_acr_io_bytes_write_file", 3, _Th4),
    _Th6 = xa_rt_data_bclo("rt_acr_clo_io_sys_stat", "rt_acr_io_sys_stat", 1, _Th5),
    _Th7 = xa_rt_data_bclo("rt_acr_clo_io_sys_mkdir", "rt_acr_io_sys_mkdir", 1, _Th6),
    _Th8 = xa_rt_data_bclo("rt_acr_clo_io_sys_rename", "rt_acr_io_sys_rename", 2, _Th7),
    xa_rt_data_bclo("rt_acr_clo_io_sys_unlink", "rt_acr_io_sys_unlink", 1, _Th8)
end).

%% Return the exact list of static .data labels defined by xa-acr-dio-data-ir.
xa_acr_dio_data_labels() ->
    [
        "acr_dio_inited",
        "acr_dio_init_lock",
        "acr_dio_nworkers",
        "acr_dio_q_lock",
        "acr_dio_q_head",
        "acr_dio_q_tail",
        "acr_dio_q_futex",
        "rt_acr_clo_io_read_file",
        "rt_acr_clo_io_write_file",
        "rt_acr_clo_io_append_file",
        "rt_acr_clo_io_bytes_write_file",
        "rt_acr_clo_io_sys_stat",
        "rt_acr_clo_io_sys_mkdir",
        "rt_acr_clo_io_sys_rename",
        "rt_acr_clo_io_sys_unlink"
    ].

%% Return the exact quad-label relocation targets referenced by xa-acr-dio-data-ir.
xa_acr_dio_reloc_targets() ->
    [
        "rt_acr_io_read_file",
        "rt_acr_io_write_file",
        "rt_acr_io_append_file",
        "rt_acr_io_bytes_write_file",
        "rt_acr_io_sys_stat",
        "rt_acr_io_sys_mkdir",
        "rt_acr_io_sys_rename",
        "rt_acr_io_sys_unlink"
    ].

%% Emit forward normalized x86-64 ASM IR for raw Linux epoll and eventfd2 syscalls.
%% Linux x86-64 numbers: epoll_create1=291, epoll_ctl=233, epoll_wait=232, eventfd2=290.
xa_acr_dio_asm_ir() ->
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
    label("rt_acr_sys_epoll_wait"),
    mov_rr(10, 1),
    mov_ri(0, 232),
    syscall(),
    ret(),
    label("rt_acr_sys_eventfd2"),
    mov_ri(0, 290),
    syscall(),
    ret()
)).

%% Declare handwritten ASM root signatures checked by xa-acr-c-check-asm-calls.
xa_acr_dio_asm_roots() ->
    [
        ["rt_acr_sys_epoll_create1", ["i64"], ["i64"]],
        ["rt_acr_sys_epoll_ctl", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_epoll_wait", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_eventfd2", ["i64", "i64"], ["i64"]]
    ].

%% Return static AIR (data ...) forms for dirty I/O env key, empty string, and errors.
% local
xa_acr_dio_data_forms() ->
    [
        [data, "acr_d_env_dirty_workers", "raw", "ALIEN_ACR_DIRTY_WORKERS="],
        [data, "acr_d_dio_empty", "string", ""],
        [data, "acr_d_msg_dio_init_err", "string", "ACR dirty I/O pool initialization error\n"]
    ].

%% Return Alien-S v2 routines for detached off-heap buffer helpers and dirty worker pool.
% local
xa_acr_dio_pool_routines() ->
    [
        [
            routine,
            "rt_acr_dio_memcpy",
            [[dst, i64], [src, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[i, i64, 0]],
                [
                    while,
                    ['<', i, n],
                    [store, i8, ['i64->ptr', dst], i, [load, i8, ['i64->ptr', src], i]],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_dio_detach_cstr",
            [[src, i64], [slen, i64], [stack_buf, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [[k, i64, 0]],
                [
                    while,
                    ['<', k, slen],
                    ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', src], k]], 0], [ret, 0, 0]],
                    ['set!', k, ['+', k, 1]]
                ]
            ],
            [
                'if',
                ['<', slen, 4096],
                [
                    progn,
                    ['call-void', "rt_acr_dio_memcpy", stack_buf, src, slen],
                    [store, i8, ['i64->ptr', stack_buf], slen, [trunc, i8, 0]],
                    [ret, stack_buf, 0]
                ],
                [
                    'let*',
                    [
                        [cap, i64, ['and', ['+', ['+', slen, 1], 4095], -4096]],
                        [buf, i64, [sys, mmap, 0, cap, 3, 34, -1, 0]]
                    ],
                    ['if', ['or', ['<=', buf, 0], ['u>', buf, -4096]], [ret, 0, 0]],
                    ['call-void', "rt_acr_dio_memcpy", buf, src, slen],
                    [store, i8, ['i64->ptr', buf], slen, [trunc, i8, 0]],
                    [ret, buf, cap]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_dio_detach_bytes",
            [[src, i64], [dlen, i64], [stack_buf, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'if',
                ['<=', dlen, 4096],
                [progn, ['call-void', "rt_acr_dio_memcpy", stack_buf, src, dlen], [ret, stack_buf, 0]],
                [
                    'let*',
                    [[cap, i64, ['and', ['+', dlen, 4095], -4096]], [buf, i64, [sys, mmap, 0, cap, 3, 34, -1, 0]]],
                    ['if', ['or', ['<=', buf, 0], ['u>', buf, -4096]], [ret, 0, 0]],
                    ['call-void', "rt_acr_dio_memcpy", buf, src, dlen],
                    [ret, buf, cap]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_dio_free_buf",
            [[buf, i64], [cap, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['and', ['!=', buf, 0], ['>', cap, 0]], ['sys-void', munmap, buf, cap]]
        ],
        [
            routine,
            "rt_acr_dio_read_stream",
            [[fd, i64]],
            '->',
            [i64, i64, i64, i64],
            [attrs, noguard],
            [
                'let*',
                [[cap, i64, 4096], [buf, i64, [sys, mmap, 0, cap, 3, 34, -1, 0]], [off, i64, 0]],
                ['if', ['or', ['<=', buf, 0], ['u>', buf, -4096]], [ret, 0, 0, 0, 1]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'if',
                        ['==', off, cap],
                        [
                            'let*',
                            [[ncap, i64, ['*', cap, 2]]],
                            ['if', ['u>', ncap, 268435456], [progn, ['sys-void', munmap, buf, cap], [ret, 0, 0, 0, 1]]],
                            [
                                'let',
                                [[nbuf, i64, [sys, mmap, 0, ncap, 3, 34, -1, 0]]],
                                [
                                    'if',
                                    ['or', ['<=', nbuf, 0], ['u>', nbuf, -4096]],
                                    [progn, ['sys-void', munmap, buf, cap], [ret, 0, 0, 0, 1]]
                                ],
                                ['call-void', "rt_acr_dio_memcpy", nbuf, buf, off],
                                ['sys-void', munmap, buf, cap],
                                ['set!', buf, nbuf],
                                ['set!', cap, ncap]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[rc, i64, [sys, read, fd, ['+', buf, off], ['-', cap, off]]]],
                        ['if', ['==', rc, -4], [continue]],
                        ['if', ['<', rc, 0], [progn, ['sys-void', munmap, buf, cap], [ret, 0, 0, 0, 1]]],
                        ['if', ['==', rc, 0], [break]],
                        ['set!', off, ['+', off, rc]]
                    ]
                ],
                [ret, buf, off, cap, 0]
            ]
        ],
        [
            routine,
            "rt_acr_dio_stat_at",
            [[dirfd, i64], [cpath, i64], [stx_flags, i64], [fstat_flags, i64], [out_i, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[buf, ptr, [alloca, 256]]],
                [memset, buf, 0, 256],
                [
                    'let',
                    [[rc, i64, [sys, statx, dirfd, cpath, stx_flags, 2047, ['ptr->i64', buf]]]],
                    [
                        'if',
                        ['==', rc, 0],
                        [
                            progn,
                            [store, i64, ['i64->ptr', out_i], 0, ['and', [zext, i64, [load, i16, buf, 28]], 65535]],
                            [store, i64, ['i64->ptr', out_i], 8, [load, i64, buf, 40]],
                            [store, i64, ['i64->ptr', out_i], 16, [load, i64, buf, 112]],
                            [ret, 0]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['==', rc, -38], ['==', rc, -1]],
                        [
                            progn,
                            [memset, buf, 0, 256],
                            ['set!', rc, [sys, newfstatat, dirfd, cpath, ['ptr->i64', buf], fstat_flags]],
                            [
                                'if',
                                ['==', rc, 0],
                                [
                                    'let',
                                    [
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
                                    [store, i64, ['i64->ptr', out_i], 8, [load, i64, buf, 48]],
                                    [store, i64, ['i64->ptr', out_i], 16, [load, i64, buf, 88]],
                                    [ret, 0]
                                ]
                            ]
                        ]
                    ],
                    [ret, rc]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_dio_stat_fd",
            [[fd, i64], [out_i, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[emp_c, i64, ['+', ['-', ['val->i64', [data, "acr_d_dio_empty"]], 2], 16]]],
                [tailcall, "rt_acr_dio_stat_at", fd, emp_c, 4096, 4096, out_i]
            ]
        ],
        [
            routine,
            "rt_acr_dio_stat_path",
            [[cpath, i64], [out_i, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_acr_dio_stat_at", -100, cpath, 2048, 0, out_i]
        ],
        [
            routine,
            "rt_acr_dio_exec_job",
            [[job, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [op, i64, [load, i64, ['i64->ptr', job], 16]],
                    [arg0, i64, [load, i64, ['i64->ptr', job], 24]],
                    [arg1, i64, [load, i64, ['i64->ptr', job], 32]],
                    [arg2, i64, [load, i64, ['i64->ptr', job], 40]],
                    [arg3, i64, [load, i64, ['i64->ptr', job], 48]],
                    [nofollow, i64, ['if', ['==', ['arch-id'], 0], 131072, 32768]]
                ],
                [
                    'if',
                    ['==', op, 1],
                    [
                        'let*',
                        [
                            [sb, i64, arg3],
                            [oflags, i64, ['or', 524288, ['if', ['==', sb, 2], nofollow, 0]]],
                            [fd, i64, [sys, openat, -100, arg0, oflags, 0]]
                        ],
                        ['if', ['<', fd, 0], [progn, [store, i64, ['i64->ptr', job], 88, 1], [ret]]],
                        [
                            'let*',
                            [
                                [st_i, i64, ['ptr->i64', [alloca, 48]]],
                                [src, i64, [call, "rt_acr_dio_stat_fd", fd, st_i]],
                                [mode, i64, ['if', ['<', src, 0], 0, [load, i64, ['i64->ptr', st_i], 0]]],
                                [fsize, i64, ['if', ['<', src, 0], 0, [load, i64, ['i64->ptr', st_i], 8]]]
                            ],
                            [
                                'if',
                                ['or', ['<', src, 0], ['==', ['and', mode, 61440], 16384]],
                                [progn, ['sys-void', close, fd], [store, i64, ['i64->ptr', job], 88, 1], [ret]]
                            ],
                            [
                                'if',
                                ['!=', ['and', mode, 61440], 32768],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', sb, 2],
                                        [progn, ['sys-void', close, fd], [store, i64, ['i64->ptr', job], 88, 1], [ret]]
                                    ],
                                    [
                                        'let-mv',
                                        [[b, i64], [n, i64], [c, i64], [e, i64]],
                                        [call, "rt_acr_dio_read_stream", fd],
                                        ['sys-void', close, fd],
                                        [store, i64, ['i64->ptr', job], 56, b],
                                        [store, i64, ['i64->ptr', job], 64, n],
                                        [store, i64, ['i64->ptr', job], 72, c],
                                        [store, i64, ['i64->ptr', job], 88, e],
                                        [ret]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['==', fsize, 0],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', sb, 2],
                                        [
                                            progn,
                                            ['sys-void', close, fd],
                                            [store, i64, ['i64->ptr', job], 56, 0],
                                            [store, i64, ['i64->ptr', job], 64, 0],
                                            [store, i64, ['i64->ptr', job], 72, 0],
                                            [store, i64, ['i64->ptr', job], 88, 0],
                                            [ret]
                                        ]
                                    ],
                                    [
                                        'let-mv',
                                        [[b, i64], [n, i64], [c, i64], [e, i64]],
                                        [call, "rt_acr_dio_read_stream", fd],
                                        ['sys-void', close, fd],
                                        [store, i64, ['i64->ptr', job], 56, b],
                                        [store, i64, ['i64->ptr', job], 64, n],
                                        [store, i64, ['i64->ptr', job], 72, c],
                                        [store, i64, ['i64->ptr', job], 88, e],
                                        [ret]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['u>', fsize, 268435456],
                                [progn, ['sys-void', close, fd], [store, i64, ['i64->ptr', job], 88, 1], [ret]]
                            ],
                            [
                                'let*',
                                [[cap, i64, ['and', ['+', fsize, 4095], -4096]], [buf, i64, [sys, mmap, 0, cap, 3, 34, -1, 0]]],
                                [
                                    'if',
                                    ['or', ['<=', buf, 0], ['u>', buf, -4096]],
                                    [progn, ['sys-void', close, fd], [store, i64, ['i64->ptr', job], 88, 1], [ret]]
                                ],
                                [
                                    'let',
                                    [[off, i64, 0]],
                                    [
                                        while,
                                        ['<', off, fsize],
                                        [
                                            'let',
                                            [[rc, i64, [sys, read, fd, ['+', buf, off], ['-', fsize, off]]]],
                                            ['if', ['==', rc, -4], [continue]],
                                            [
                                                'if',
                                                ['<', rc, 0],
                                                [
                                                    progn,
                                                    ['sys-void', munmap, buf, cap],
                                                    ['sys-void', close, fd],
                                                    [store, i64, ['i64->ptr', job], 88, 1],
                                                    [ret]
                                                ]
                                            ],
                                            ['if', ['==', rc, 0], [break]],
                                            ['set!', off, ['+', off, rc]]
                                        ]
                                    ],
                                    ['sys-void', close, fd],
                                    [store, i64, ['i64->ptr', job], 56, buf],
                                    [store, i64, ['i64->ptr', job], 64, off],
                                    [store, i64, ['i64->ptr', job], 72, cap],
                                    [store, i64, ['i64->ptr', job], 88, 0],
                                    [ret]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['or', ['==', op, 2], ['==', op, 3]],
                    [
                        'let*',
                        [
                            [sb, i64, arg3],
                            [base_fl, i64, ['if', ['==', op, 2], 524865, 525377]],
                            [oflags, i64, ['or', base_fl, ['if', ['or', ['==', op, 3], ['==', sb, 2]], nofollow, 0]]],
                            [fd, i64, [sys, openat, -100, arg0, oflags, 420]]
                        ],
                        ['if', ['<', fd, 0], [progn, [store, i64, ['i64->ptr', job], 88, 1], [ret]]],
                        [
                            'if',
                            ['==', sb, 2],
                            [
                                'let*',
                                [
                                    [st_i, i64, ['ptr->i64', [alloca, 48]]],
                                    [src, i64, [call, "rt_acr_dio_stat_fd", fd, st_i]],
                                    [mode, i64, ['if', ['<', src, 0], 0, [load, i64, ['i64->ptr', st_i], 0]]]
                                ],
                                [
                                    'if',
                                    ['or', ['<', src, 0], ['!=', ['and', mode, 61440], 32768]],
                                    [progn, ['sys-void', close, fd], [store, i64, ['i64->ptr', job], 88, 1], [ret]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[wrc, i64, [call, "rt_w1s_write_all_chk", fd, arg1, arg2]]],
                            ['sys-void', close, fd],
                            [store, i64, ['i64->ptr', job], 88, ['if', ['<', wrc, 0], 1, 0]],
                            [ret]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', op, 4],
                    [
                        'let*',
                        [
                            [m, i64, ['and', arg3, 4095]],
                            [sb, i64, [sar, arg3, 16]],
                            [oflags, i64, ['or', 524865, ['if', ['==', sb, 2], nofollow, 0]]],
                            [fd, i64, [sys, openat, -100, arg0, oflags, m]]
                        ],
                        ['if', ['<', fd, 0], [progn, [store, i64, ['i64->ptr', job], 88, 1], [ret]]],
                        [
                            'if',
                            ['==', sb, 2],
                            [
                                'let*',
                                [
                                    [st_i, i64, ['ptr->i64', [alloca, 48]]],
                                    [src, i64, [call, "rt_acr_dio_stat_fd", fd, st_i]],
                                    [st_mode, i64, ['if', ['<', src, 0], 0, [load, i64, ['i64->ptr', st_i], 0]]]
                                ],
                                [
                                    'if',
                                    ['or', ['<', src, 0], ['!=', ['and', st_mode, 61440], 32768]],
                                    [progn, ['sys-void', close, fd], [store, i64, ['i64->ptr', job], 88, 1], [ret]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[off, i64, 0]],
                            [
                                while,
                                ['<', off, arg2],
                                [
                                    'let',
                                    [[rc, i64, [sys, write, fd, ['+', arg1, off], ['-', arg2, off]]]],
                                    ['if', ['==', rc, -4], [continue]],
                                    [
                                        'if',
                                        ['<=', rc, 0],
                                        [progn, ['sys-void', close, fd], [store, i64, ['i64->ptr', job], 88, 1], [ret]]
                                    ],
                                    ['set!', off, ['+', off, rc]]
                                ]
                            ],
                            ['sys-void', fchmod, fd, m],
                            ['sys-void', close, fd],
                            [store, i64, ['i64->ptr', job], 88, 0],
                            [ret]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', op, 5],
                    [
                        'let*',
                        [[st_i, i64, ['ptr->i64', [alloca, 48]]], [rc, i64, [call, "rt_acr_dio_stat_path", arg0, st_i]]],
                        [store, i64, ['i64->ptr', job], 56, rc],
                        [
                            'if',
                            ['>=', rc, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', job], 64, [load, i64, ['i64->ptr', st_i], 0]],
                                [store, i64, ['i64->ptr', job], 72, [load, i64, ['i64->ptr', st_i], 8]],
                                [store, i64, ['i64->ptr', job], 80, [load, i64, ['i64->ptr', st_i], 16]]
                            ]
                        ],
                        [store, i64, ['i64->ptr', job], 88, 0],
                        [ret]
                    ]
                ],
                [
                    'if',
                    ['==', op, 6],
                    [
                        'let',
                        [[rc, i64, [sys, mkdirat, -100, arg0, 493]]],
                        [store, i64, ['i64->ptr', job], 56, rc],
                        [store, i64, ['i64->ptr', job], 88, 0],
                        [ret]
                    ]
                ],
                [
                    'if',
                    ['==', op, 7],
                    [
                        'let',
                        [[rc, i64, [sys, renameat, -100, arg0, -100, arg1]]],
                        [store, i64, ['i64->ptr', job], 56, rc],
                        [store, i64, ['i64->ptr', job], 88, 0],
                        [ret]
                    ]
                ],
                [
                    'if',
                    ['==', op, 8],
                    [
                        'let',
                        [[rc, i64, [sys, unlinkat, -100, arg0, 0]]],
                        [store, i64, ['i64->ptr', job], 56, rc],
                        [store, i64, ['i64->ptr', job], 88, 0],
                        [ret]
                    ]
                ],
                [
                    'if',
                    ['==', op, 9],
                    [
                        'let',
                        [[epfd, i64, [call, "rt_acr_sys_epoll_create1", 524288]]],
                        [
                            'if',
                            ['<', epfd, 0],
                            [progn, [store, i64, ['i64->ptr', job], 56, epfd], [store, i64, ['i64->ptr', job], 88, epfd], [ret]]
                        ],
                        [
                            'let',
                            [
                                [evfd, i64, [call, "rt_acr_sys_eventfd2", 0, 526336]],
                                [ev_i, i64, ['ptr->i64', [alloca, 16]]],
                                [out_ev_i, i64, ['ptr->i64', [alloca, 16]]]
                            ],
                            [
                                'if',
                                ['>=', evfd, 0],
                                [
                                    progn,
                                    [store, i32, ['i64->ptr', ev_i], 0, [trunc, i32, 1]],
                                    [store, i64, ['i64->ptr', ev_i], 4, evfd],
                                    [call, "rt_acr_sys_epoll_ctl", epfd, 1, evfd, ev_i]
                                ]
                            ],
                            [store, i32, ['i64->ptr', ev_i], 0, [trunc, i32, arg1]],
                            [store, i64, ['i64->ptr', ev_i], 4, arg0],
                            [
                                'let',
                                [[ctl_rc, i64, [call, "rt_acr_sys_epoll_ctl", epfd, 1, arg0, ev_i]]],
                                [
                                    'if',
                                    ['<', ctl_rc, 0],
                                    [
                                        progn,
                                        ['if', ['>=', evfd, 0], ['sys-void', close, evfd]],
                                        ['sys-void', close, epfd],
                                        [store, i64, ['i64->ptr', job], 56, ctl_rc],
                                        [store, i64, ['i64->ptr', job], 88, ctl_rc],
                                        [ret]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[rc, i64, 0]],
                                [
                                    while,
                                    ['==', 1, 1],
                                    ['set!', rc, [call, "rt_acr_sys_epoll_wait", epfd, out_ev_i, 1, arg2]],
                                    ['if', ['!=', rc, -4], [break]]
                                ],
                                ['if', ['>=', evfd, 0], ['sys-void', close, evfd]],
                                ['sys-void', close, epfd],
                                [
                                    'if',
                                    ['>', rc, 0],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', job], 56, [zext, i64, [load, i32, ['i64->ptr', out_ev_i], 0]]],
                                        [store, i64, ['i64->ptr', job], 88, 0]
                                    ],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', job], 56, rc],
                                        [store, i64, ['i64->ptr', job], 88, ['if', ['<', rc, 0], rc, 0]]
                                    ]
                                ],
                                [ret]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_dio_worker_entry",
            [[wid, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [qlk, i64, ['sym-addr', "acr_dio_q_lock"]],
                    [qhd, i64, ['sym-addr', "acr_dio_q_head"]],
                    [qtl, i64, ['sym-addr', "acr_dio_q_tail"]],
                    [qft, i64, ['sym-addr', "acr_dio_q_futex"]]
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
                                ['if', ['==', nxt, 0], [store, i64, ['i64->ptr', qtl], 0, 0]]
                            ],
                            ['set!', seq, [load, i64, ['i64->ptr', qft], 0]]
                        ],
                        ['call-void', "rt_spin_unlock", qlk],
                        ['if', ['==', job, 0], [progn, ['sys-void', futex, qft, 128, seq, 0, 0, 0], [continue]]],
                        [
                            'let',
                            [[act, i64, [load, i64, ['i64->ptr', job], 8]]],
                            ['call-void', "rt_acr_dio_exec_job", job],
                            [store, i64, ['i64->ptr', act], 200, [load, i64, ['i64->ptr', job], 56]],
                            [store, i64, ['i64->ptr', act], 208, [load, i64, ['i64->ptr', job], 88]],
                            ['call-void', "rt_acr_wake_from_io", act]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_dio_ensure",
            nil,
            '->',
            nil,
            [attrs, noguard],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_dio_inited"]], 0], 0], [ret]],
            ['call-void', "rt_w2p_enter_multicore"],
            [
                'let',
                [[lk, i64, ['sym-addr', "acr_dio_init_lock"]]],
                ['call-void', "rt_spin_lock", lk],
                [
                    'if',
                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_dio_inited"]], 0], 0],
                    [progn, ['call-void', "rt_spin_unlock", lk], [ret]]
                ],
                [
                    'let',
                    [
                        [
                            nw,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_dirty_workers"]], 24, 2, 1, 16]
                        ],
                        [i, i64, 0]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_dio_nworkers"]], 0, nw],
                    [
                        while,
                        ['<', i, nw],
                        [
                            'let',
                            [[stk, i64, [sys, mmap, 0, 524288, 3, 34, -1, 0]]],
                            [
                                'if',
                                ['or', ['<=', stk, 0], ['u>', stk, -4096]],
                                [
                                    progn,
                                    ['call-void', "rt_spin_unlock", lk],
                                    ['call-void', "rt_fatal_str", [data, "acr_d_msg_dio_init_err"]],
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
                                    ['call-void', "rt_fatal_str", [data, "acr_d_msg_dio_init_err"]],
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
                                        ['call-void', "rt_fatal_str", [data, "acr_d_msg_dio_init_err"]],
                                        [ret]
                                    ]
                                ],
                                [
                                    'let',
                                    [
                                        [
                                            tid,
                                            i64,
                                            [call, "rt_clone_thread", ['sym-addr', "rt_acr_dio_worker_entry"], i, ['+', stk, 524272], tc]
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
                                            ['call-void', "rt_fatal_str", [data, "acr_d_msg_dio_init_err"]],
                                            [ret]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_dio_inited"]], 0, 1],
                    ['call-void', "rt_spin_unlock", lk]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_dio_submit_and_wait",
            [[act, i64], [job, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_acr_dio_ensure"],
            [store, i64, ['i64->ptr', job], 0, 0],
            [store, i64, ['i64->ptr', job], 8, act],
            ['store-rel', i64, ['i64->ptr', act], 216, 0],
            [
                'let',
                [
                    [qlk, i64, ['sym-addr', "acr_dio_q_lock"]],
                    [qhd, i64, ['sym-addr', "acr_dio_q_head"]],
                    [qtl, i64, ['sym-addr', "acr_dio_q_tail"]],
                    [qft, i64, ['sym-addr', "acr_dio_q_futex"]]
                ],
                ['call-void', "rt_spin_lock", qlk],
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
                [xadd, i64, ['i64->ptr', qft], 0, 1],
                ['call-void', "rt_spin_unlock", qlk],
                ['sys-void', futex, qft, 129, 1, 0, 0, 0]
            ],
            ['call-void', "rt_acr_park_wait_io", act]
        ]
    ].

%% Return Alien-S v2 routines for epoll_wait_fd and the 8 nonblocking dirty-pool FS builtins.
% local
xa_acr_dio_abi_routines() ->
    [
        [
            routine,
            "rt_acr_epoll_wait_fd",
            [[fd_i64, i64], [events_i64, i64], [timeout_ms_i64, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [job, i64, ['ptr->i64', [alloca, 128]]],
                    [
                        tmo,
                        i64,
                        ['if', ['or', ['<', timeout_ms_i64, 0], ['>', timeout_ms_i64, 60000]], 60000, timeout_ms_i64]
                    ]
                ],
                [store, i64, ['i64->ptr', job], 16, 9],
                [store, i64, ['i64->ptr', job], 24, fd_i64],
                [store, i64, ['i64->ptr', job], 32, events_i64],
                [store, i64, ['i64->ptr', job], 40, tmo],
                [store, i64, ['i64->ptr', job], 48, 0],
                ['call-void', "rt_acr_dio_submit_and_wait", act, job],
                [ret, [load, i64, ['i64->ptr', job], 56]]
            ]
        ],
        [
            routine,
            "rt_acr_io_read_file",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [po, i64, ['-', ['val->i64', path], 2]],
                    [plen, i64, [load, i64, ['i64->ptr', po], 8]],
                    [sb, i64, ['tc-load', sandbox]],
                    [pstack, i64, ['ptr->i64', [alloca, 4096]]],
                    [job, i64, ['ptr->i64', [alloca, 128]]]
                ],
                [
                    'let-mv',
                    [[pbuf, i64], [pcap, i64]],
                    [call, "rt_acr_dio_detach_cstr", ['+', po, 16], plen, pstack],
                    ['if', ['==', pbuf, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [store, i64, ['i64->ptr', job], 16, 1],
                    [store, i64, ['i64->ptr', job], 24, pbuf],
                    [store, i64, ['i64->ptr', job], 32, 0],
                    [store, i64, ['i64->ptr', job], 40, 0],
                    [store, i64, ['i64->ptr', job], 48, sb],
                    ['call-void', "rt_acr_dio_submit_and_wait", act, job],
                    ['call-void', "rt_acr_dio_free_buf", pbuf, pcap],
                    [
                        'let',
                        [
                            [err, i64, [load, i64, ['i64->ptr', job], 88]],
                            [rbuf, i64, [load, i64, ['i64->ptr', job], 56]],
                            [rlen, i64, [load, i64, ['i64->ptr', job], 64]],
                            [rcap, i64, [load, i64, ['i64->ptr', job], 72]]
                        ],
                        [
                            'if',
                            ['!=', err, 0],
                            [
                                progn,
                                ['call-void', "rt_acr_dio_free_buf", rbuf, rcap],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'if',
                            ['==', rlen, 0],
                            [progn, ['call-void', "rt_acr_dio_free_buf", rbuf, rcap], [ret, [data, "acr_d_dio_empty"]]]
                        ],
                        [
                            'if',
                            ['==', sb, 2],
                            [
                                'let*',
                                [
                                    [tc, i64, ['tc-load', base]],
                                    [totb, i64, ['and', ['+', rlen, 24], -8]],
                                    [used_sb, i64, ['-', ['hp-get'], [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                    [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                                ],
                                [
                                    'if',
                                    ['or', ['u>', used_sb, mlft], ['u>', totb, ['-', mlft, used_sb]]],
                                    [
                                        progn,
                                        ['call-void', "rt_acr_dio_free_buf", rbuf, rcap],
                                        ['call-void', "rt_w1s_fatal_sb_mem"],
                                        [ret, [nil]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [[out, val, [call, "rt_w1s_str_alloc_large", rlen]], [oo, i64, ['-', ['val->i64', out], 2]]],
                            ['call-void', "rt_acr_dio_memcpy", ['+', oo, 16], rbuf, rlen],
                            [store, i64, ['i64->ptr', oo], 8, rlen],
                            [store, i8, ['i64->ptr', ['+', oo, 16]], rlen, [trunc, i8, 0]],
                            ['call-void', "rt_acr_dio_free_buf", rbuf, rcap],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_io_write_file",
            [[path, val], [content, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                ['!=', ['and', ['val->i64', path], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            [
                'if',
                ['!=', ['and', ['val->i64', content], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [po, i64, ['-', ['val->i64', path], 2]],
                    [plen, i64, [load, i64, ['i64->ptr', po], 8]],
                    [co, i64, ['-', ['val->i64', content], 2]],
                    [clen, i64, [load, i64, ['i64->ptr', co], 8]],
                    [sb, i64, ['tc-load', sandbox]],
                    [pstack, i64, ['ptr->i64', [alloca, 4096]]],
                    [dstack, i64, ['ptr->i64', [alloca, 4096]]],
                    [job, i64, ['ptr->i64', [alloca, 128]]]
                ],
                [
                    'let-mv',
                    [[pbuf, i64], [pcap, i64]],
                    [call, "rt_acr_dio_detach_cstr", ['+', po, 16], plen, pstack],
                    ['if', ['==', pbuf, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [
                        'let-mv',
                        [[dbuf, i64], [dcap, i64]],
                        [call, "rt_acr_dio_detach_bytes", ['+', co, 16], clen, dstack],
                        [
                            'if',
                            ['==', dbuf, 0],
                            [
                                progn,
                                ['call-void', "rt_acr_dio_free_buf", pbuf, pcap],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ]
                        ],
                        [store, i64, ['i64->ptr', job], 16, 2],
                        [store, i64, ['i64->ptr', job], 24, pbuf],
                        [store, i64, ['i64->ptr', job], 32, dbuf],
                        [store, i64, ['i64->ptr', job], 40, clen],
                        [store, i64, ['i64->ptr', job], 48, sb],
                        ['call-void', "rt_acr_dio_submit_and_wait", act, job],
                        ['call-void', "rt_acr_dio_free_buf", dbuf, dcap],
                        ['call-void', "rt_acr_dio_free_buf", pbuf, pcap],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', job], 88], 0],
                            [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                        ],
                        [ret, [true]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_io_append_file",
            [[path, val], [content, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            [
                'if',
                ['!=', ['and', ['val->i64', path], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            [
                'if',
                ['!=', ['and', ['val->i64', content], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [po, i64, ['-', ['val->i64', path], 2]],
                    [plen, i64, [load, i64, ['i64->ptr', po], 8]],
                    [co, i64, ['-', ['val->i64', content], 2]],
                    [clen, i64, [load, i64, ['i64->ptr', co], 8]],
                    [sb, i64, ['tc-load', sandbox]],
                    [pstack, i64, ['ptr->i64', [alloca, 4096]]],
                    [dstack, i64, ['ptr->i64', [alloca, 4096]]],
                    [job, i64, ['ptr->i64', [alloca, 128]]]
                ],
                [
                    'let-mv',
                    [[pbuf, i64], [pcap, i64]],
                    [call, "rt_acr_dio_detach_cstr", ['+', po, 16], plen, pstack],
                    ['if', ['==', pbuf, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [
                        'let-mv',
                        [[dbuf, i64], [dcap, i64]],
                        [call, "rt_acr_dio_detach_bytes", ['+', co, 16], clen, dstack],
                        [
                            'if',
                            ['==', dbuf, 0],
                            [
                                progn,
                                ['call-void', "rt_acr_dio_free_buf", pbuf, pcap],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ]
                        ],
                        [store, i64, ['i64->ptr', job], 16, 3],
                        [store, i64, ['i64->ptr', job], 24, pbuf],
                        [store, i64, ['i64->ptr', job], 32, dbuf],
                        [store, i64, ['i64->ptr', job], 40, clen],
                        [store, i64, ['i64->ptr', job], 48, sb],
                        ['call-void', "rt_acr_dio_submit_and_wait", act, job],
                        ['call-void', "rt_acr_dio_free_buf", dbuf, dcap],
                        ['call-void', "rt_acr_dio_free_buf", pbuf, pcap],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', job], 88], 0],
                            [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                        ],
                        [ret, [true]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_io_bytes_write_file",
            [[data_v, val], [path, val], [mode, val]],
            '->',
            [val],
            ['call-void', "rt_sb_chk_cap", 4],
            [
                'let',
                [
                    [sb, i64, ['tc-load', sandbox]],
                    [wp, i64, ['val->i64', path]],
                    [wd, i64, ['val->i64', data_v]],
                    [wm, i64, ['val->i64', mode]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wp, 7], 2], ['!=', ['and', wd, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', wm, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let*',
                    [[po, i64, ['-', wp, 2]], [plen, i64, [load, i64, ['i64->ptr', po], 8]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, plen],
                        [
                            'if',
                            ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', po, 16]], i]], 0],
                            [progn, ['call-void', "rt_err_nul"], [ret, [nil]]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [
                        'let*',
                        [
                            [act, i64, [call, "rt_acr_current_actor"]],
                            [do_, i64, ['-', wd, 2]],
                            [dlen, i64, [load, i64, ['i64->ptr', do_], 8]],
                            [m, i64, ['and', [sar, wm, 3], 4095]],
                            [pstack, i64, ['ptr->i64', [alloca, 4096]]],
                            [dstack, i64, ['ptr->i64', [alloca, 4096]]],
                            [job, i64, ['ptr->i64', [alloca, 128]]]
                        ],
                        [
                            'let-mv',
                            [[pbuf, i64], [pcap, i64]],
                            [call, "rt_acr_dio_detach_cstr", ['+', po, 16], plen, pstack],
                            ['if', ['==', pbuf, 0], [progn, ['call-void', "rt_err_io"], [ret, [nil]]]],
                            [
                                'let-mv',
                                [[dbuf, i64], [dcap, i64]],
                                [call, "rt_acr_dio_detach_bytes", ['+', do_, 16], dlen, dstack],
                                [
                                    'if',
                                    ['==', dbuf, 0],
                                    [progn, ['call-void', "rt_acr_dio_free_buf", pbuf, pcap], ['call-void', "rt_err_io"], [ret, [nil]]]
                                ],
                                [store, i64, ['i64->ptr', job], 16, 4],
                                [store, i64, ['i64->ptr', job], 24, pbuf],
                                [store, i64, ['i64->ptr', job], 32, dbuf],
                                [store, i64, ['i64->ptr', job], 40, dlen],
                                [store, i64, ['i64->ptr', job], 48, ['or', m, [shl, sb, 16]]],
                                ['call-void', "rt_acr_dio_submit_and_wait", act, job],
                                ['call-void', "rt_acr_dio_free_buf", dbuf, dcap],
                                ['call-void', "rt_acr_dio_free_buf", pbuf, pcap],
                                [
                                    'if',
                                    ['!=', [load, i64, ['i64->ptr', job], 88], 0],
                                    [progn, ['call-void', "rt_err_io"], [ret, [nil]]]
                                ],
                                [ret, [true]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_io_sys_stat",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [po, i64, ['-', ['val->i64', path], 2]],
                    [plen, i64, [load, i64, ['i64->ptr', po], 8]],
                    [pstack, i64, ['ptr->i64', [alloca, 4096]]],
                    [job, i64, ['ptr->i64', [alloca, 128]]]
                ],
                [
                    'let-mv',
                    [[pbuf, i64], [pcap, i64]],
                    [call, "rt_acr_dio_detach_cstr", ['+', po, 16], plen, pstack],
                    ['if', ['==', pbuf, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [store, i64, ['i64->ptr', job], 16, 5],
                    [store, i64, ['i64->ptr', job], 24, pbuf],
                    [store, i64, ['i64->ptr', job], 32, 0],
                    [store, i64, ['i64->ptr', job], 40, 0],
                    [store, i64, ['i64->ptr', job], 48, 0],
                    ['call-void', "rt_acr_dio_submit_and_wait", act, job],
                    ['call-void', "rt_acr_dio_free_buf", pbuf, pcap],
                    [
                        'let',
                        [[rc, i64, [load, i64, ['i64->ptr', job], 56]]],
                        [
                            'if',
                            ['<', rc, 0],
                            [
                                'if',
                                ['or', ['==', rc, -2], ['==', rc, -20], ['==', rc, -36]],
                                [ret, [nil]],
                                [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [mode, i64, [load, i64, ['i64->ptr', job], 64]],
                                [fsize, i64, [load, i64, ['i64->ptr', job], 72]],
                                [mtime, i64, [load, i64, ['i64->ptr', job], 80]],
                                [dir_v, val, ['if', ['==', ['and', mode, 61440], 16384], [true], [nil]]],
                                [l1, val, [call, "rt_b_cons", dir_v, [nil]]],
                                [l2, val, [call, "rt_b_cons", ['fix-word', [shl, mode, 3]], l1]],
                                [mt_v, val, [call, "rt_i64_to_val", mtime]],
                                [l3, val, [call, "rt_b_cons", mt_v, l2]],
                                [sz_v, val, [call, "rt_i64_to_val", fsize]]
                            ],
                            [tailcall, "rt_b_cons", sz_v, l3]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_io_sys_mkdir",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [po, i64, ['-', ['val->i64', path], 2]],
                    [plen, i64, [load, i64, ['i64->ptr', po], 8]],
                    [pstack, i64, ['ptr->i64', [alloca, 4096]]],
                    [job, i64, ['ptr->i64', [alloca, 128]]]
                ],
                [
                    'let-mv',
                    [[pbuf, i64], [pcap, i64]],
                    [call, "rt_acr_dio_detach_cstr", ['+', po, 16], plen, pstack],
                    ['if', ['==', pbuf, 0], [ret, [nil]]],
                    [store, i64, ['i64->ptr', job], 16, 6],
                    [store, i64, ['i64->ptr', job], 24, pbuf],
                    [store, i64, ['i64->ptr', job], 32, 0],
                    [store, i64, ['i64->ptr', job], 40, 0],
                    [store, i64, ['i64->ptr', job], 48, 0],
                    ['call-void', "rt_acr_dio_submit_and_wait", act, job],
                    ['call-void', "rt_acr_dio_free_buf", pbuf, pcap],
                    [
                        'let',
                        [[rc, i64, [load, i64, ['i64->ptr', job], 56]]],
                        [ret, ['if', ['or', ['==', rc, 0], ['==', rc, -17]], [true], [nil]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_io_sys_rename",
            [[src, val], [dst, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            ['call-void', "rt_w1s_str_check_no_nul", src],
            ['call-void', "rt_w1s_str_check_no_nul", dst],
            [
                'let*',
                [
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [so, i64, ['-', ['val->i64', src], 2]],
                    [slen, i64, [load, i64, ['i64->ptr', so], 8]],
                    [do_, i64, ['-', ['val->i64', dst], 2]],
                    [dlen, i64, [load, i64, ['i64->ptr', do_], 8]],
                    [sstack, i64, ['ptr->i64', [alloca, 4096]]],
                    [dstack, i64, ['ptr->i64', [alloca, 4096]]],
                    [job, i64, ['ptr->i64', [alloca, 128]]]
                ],
                [
                    'let-mv',
                    [[sbuf, i64], [scap, i64]],
                    [call, "rt_acr_dio_detach_cstr", ['+', so, 16], slen, sstack],
                    ['if', ['==', sbuf, 0], [ret, [nil]]],
                    [
                        'let-mv',
                        [[dbuf, i64], [dcap, i64]],
                        [call, "rt_acr_dio_detach_cstr", ['+', do_, 16], dlen, dstack],
                        ['if', ['==', dbuf, 0], [progn, ['call-void', "rt_acr_dio_free_buf", sbuf, scap], [ret, [nil]]]],
                        [store, i64, ['i64->ptr', job], 16, 7],
                        [store, i64, ['i64->ptr', job], 24, sbuf],
                        [store, i64, ['i64->ptr', job], 32, dbuf],
                        [store, i64, ['i64->ptr', job], 40, 0],
                        [store, i64, ['i64->ptr', job], 48, 0],
                        ['call-void', "rt_acr_dio_submit_and_wait", act, job],
                        ['call-void', "rt_acr_dio_free_buf", dbuf, dcap],
                        ['call-void', "rt_acr_dio_free_buf", sbuf, scap],
                        [ret, ['if', ['==', [load, i64, ['i64->ptr', job], 56], 0], [true], [nil]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_io_sys_unlink",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [po, i64, ['-', ['val->i64', path], 2]],
                    [plen, i64, [load, i64, ['i64->ptr', po], 8]],
                    [pstack, i64, ['ptr->i64', [alloca, 4096]]],
                    [job, i64, ['ptr->i64', [alloca, 128]]]
                ],
                [
                    'let-mv',
                    [[pbuf, i64], [pcap, i64]],
                    [call, "rt_acr_dio_detach_cstr", ['+', po, 16], plen, pstack],
                    ['if', ['==', pbuf, 0], [ret, [nil]]],
                    [store, i64, ['i64->ptr', job], 16, 8],
                    [store, i64, ['i64->ptr', job], 24, pbuf],
                    [store, i64, ['i64->ptr', job], 32, 0],
                    [store, i64, ['i64->ptr', job], 40, 0],
                    [store, i64, ['i64->ptr', job], 48, 0],
                    ['call-void', "rt_acr_dio_submit_and_wait", act, job],
                    ['call-void', "rt_acr_dio_free_buf", pbuf, pcap],
                    [ret, ['if', ['==', [load, i64, ['i64->ptr', job], 56], 0], [true], [nil]]]
                ]
            ]
        ]
    ].

%% Return the complete list of trusted Alien-S v2 forms for the ACR dirty I/O module.
xa_acr_dio_forms() ->
    xa_acr_dio_concat([xa_acr_dio_data_forms(), xa_acr_dio_pool_routines(), xa_acr_dio_abi_routines()]).

%% Return the exact signature allowlist matching every (routine ...) in xa-acr-dio-forms.
xa_acr_dio_expected_sigs() ->
    [
        ["rt_acr_dio_memcpy", ["i64", "i64", "i64"], nil],
        ["rt_acr_dio_detach_cstr", ["i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_dio_detach_bytes", ["i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_dio_free_buf", ["i64", "i64"], nil],
        ["rt_acr_dio_read_stream", ["i64"], ["i64", "i64", "i64", "i64"]],
        ["rt_acr_dio_stat_at", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_dio_stat_fd", ["i64", "i64"], ["i64"]],
        ["rt_acr_dio_stat_path", ["i64", "i64"], ["i64"]],
        ["rt_acr_dio_exec_job", ["i64"], nil],
        ["rt_acr_dio_worker_entry", ["i64"], nil],
        ["rt_acr_dio_ensure", nil, nil],
        ["rt_acr_dio_submit_and_wait", ["i64", "i64"], nil],
        ["rt_acr_epoll_wait_fd", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_io_read_file", ["val"], ["val"]],
        ["rt_acr_io_write_file", ["val", "val"], ["val"]],
        ["rt_acr_io_append_file", ["val", "val"], ["val"]],
        ["rt_acr_io_bytes_write_file", ["val", "val", "val"], ["val"]],
        ["rt_acr_io_sys_stat", ["val"], ["val"]],
        ["rt_acr_io_sys_mkdir", ["val"], ["val"]],
        ["rt_acr_io_sys_rename", ["val", "val"], ["val"]],
        ["rt_acr_io_sys_unlink", ["val"], ["val"]]
    ].

%% Extend fn-lbl-map with first-class ACR dirty I/O builtin closure mappings.
xa_acr_dio_bclo_fn_lbls(FnLblMap) ->
    _Th1 = FnLblMap,
    _Th2 = xa_sb_put("__acr_b_read_file", ["rt_acr_io_read_file", "rt_acr_clo_io_read_file", 1], _Th1),
    _Th3 = xa_sb_put("__acr_b_write_file", ["rt_acr_io_write_file", "rt_acr_clo_io_write_file", 2], _Th2),
    _Th4 = xa_sb_put("__acr_b_append_file", ["rt_acr_io_append_file", "rt_acr_clo_io_append_file", 2], _Th3),
    _Th5 = xa_sb_put(
        "__acr_b_bytes_write_file",
        ["rt_acr_io_bytes_write_file", "rt_acr_clo_io_bytes_write_file", 3],
        _Th4
    ),
    _Th6 = xa_sb_put("__acr_b_sys_stat", ["rt_acr_io_sys_stat", "rt_acr_clo_io_sys_stat", 1], _Th5),
    _Th7 = xa_sb_put("__acr_b_sys_mkdir", ["rt_acr_io_sys_mkdir", "rt_acr_clo_io_sys_mkdir", 1], _Th6),
    _Th8 = xa_sb_put("__acr_b_sys_rename", ["rt_acr_io_sys_rename", "rt_acr_clo_io_sys_rename", 2], _Th7),
    xa_sb_put("__acr_b_sys_unlink", ["rt_acr_io_sys_unlink", "rt_acr_clo_io_sys_unlink", 1], _Th8).

%% Construct the combined ACR runtime + dirty I/O manifest for compilation & verification.
xa_acr_dio_combined_manifest() ->
    xa_acr_mk_manifest(
        "xa_acr_runtime_dio",
        xa_append_fast(xa_acr_rt_forms(), xa_acr_dio_forms()),
        xa_append_fast(xa_acr_rt_expected_sigs(), xa_acr_dio_expected_sigs()),
        nil,
        xa_append_fast(xa_acr_rt_asm_ir(), xa_acr_dio_asm_ir()),
        xa_append_fast(xa_acr_rt_asm_roots(), xa_acr_dio_asm_roots()),
        xa_append_fast(xa_acr_rt_data_ir(), xa_acr_dio_data_ir()),
        xa_append_fast(xa_acr_rt_data_labels(), xa_acr_dio_data_labels()),
        xa_append_fast(xa_acr_rt_reloc_targets(), xa_acr_dio_reloc_targets())
    ).

%% Verify combined ACR runtime + dirty I/O manifest validation, ASM roots, and AIR verification.
xa_acr_selftest_dirty_io() ->
    Man = xa_acr_dio_combined_manifest(),
    Vr = xa_acr_validate_manifest(Man),
    case (not al_truthy(xa_acr_ok_p(Vr))) of
        true -> error(("acr-dio-selftest: manifest validation failed: " ++ al_cdr(Vr)));
        false ->
            Vv = al_cdr(Vr),
            OptData = al_nth(0, Vv),
            OptRforms = al_nth(1, Vv),
            OptSigs = al_nth(2, Vv),
            StockRaw = xa_air_rt_full_raw_and_lbl_map(),
            MergedSigs = xa_acr_merge_map(OptSigs, al_nth(2, StockRaw)),
            OptFns0 = xa_air_rt_lower_routines(OptRforms, "x86-64", MergedSigs),
            OptFns = xa_air_l_fix_effects_opts(OptFns0, true),
            _AsmOk = xa_acr_check_asm_calls(OptFns, xa_acr_man_asm_roots(Man)),
            OptLmod = xa_air_mk_mod(xa_acr_man_name(Man), OptData, OptFns, ["privileged"]),
            Ver = xa_air_verify_mod_opts(OptLmod, true),
            case al_null(al_nth(0, Ver)) of
                true -> error(("acr-dio-selftest: AIR verify failed: " ++ xa_be_x64_join_errs(al_nth(1, Ver))));
                false -> ("acr-dio-selftest ok (" ++ al_str(xa_list_len(OptFns)) ++ " routines, " ++ al_str(xa_list_len(xa_acr_man_asm_roots(Man))) ++ " asm roots, " ++ al_str(xa_list_len(xa_acr_man_data_labels(Man))) ++ " data labels, AIR verified)")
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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

