% [Alien pure view (erlang) | 13 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_upb_routines/0, xa_acr_upb_expected_sigs/0, xa_acr_upb_uring_data_ir/0]).

%% Return the environment key read once when the DEFER ring mode is chosen.
% local
xa_acr_upb_data_forms() ->
    [
        [data, "acr_d_env_uring_pbuf", "raw", "ALIEN_ACR_URING_PBUF="],
        [data, "acr_d_env_uring_send_all", "raw", "ALIEN_ACR_URING_SEND_ALL="]
    ].

%% Return the provided-buffer-ring lifecycle routines: mode choice, setup, teardown and
%% buffer return. Setup runs on the enabled ring owner under the shard lock.
% local
xa_acr_upb_ring_routines() ->
    [
        [
            routine,
            "rt_acr_upb_choose",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [
                        v,
                        i64,
                        [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring_pbuf"]], 21, 1, 0, 256]
                    ],
                    [
                        sa,
                        i64,
                        [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring_send_all"]], 25, 0, 0, 1]
                    ],
                    [n, i64, 2]
                ],
                ['if', ['==', v, 1], ['set!', v, 256]],
                [while, ['<=', [shl, n, 1], v], ['set!', n, [shl, n, 1]]],
                [
                    'store-rel',
                    i64,
                    ['i64->ptr', ['sym-addr', "acr_uring_pbuf_on"]],
                    0,
                    ['if', ['<', v, 2], 0, ['or', n, [shl, sa, 16]]]
                ],
                [ret, 12801]
            ]
        ],
        [
            routine,
            "rt_acr_upb_setup",
            [[r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [n, i64, ['and', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_pbuf_on"]], 0], 65535]],
                    [st, i64, ['if', ['<', n, 2], 0, [sys, mmap, 0, 2105344, 3, 34, -1, 0]]]
                ],
                ['if', ['or', ['<=', st, 0], ['u>', st, -4096]], [ret, 0]],
                [
                    'let',
                    [
                        [base, i64, [sys, mmap, 0, [shl, n, 12], 3, 34, -1, 0]],
                        [reg, i64, ['ptr->i64', [alloca, 40]]],
                        [i, i64, 0]
                    ],
                    [
                        'if',
                        ['or', ['<=', base, 0], ['u>', base, -4096]],
                        [progn, ['sys-void', munmap, st, 2105344], [ret, 0]]
                    ],
                    [
                        while,
                        ['<', i, n],
                        [
                            'let',
                            [[e, i64, ['+', st, [shl, i, 4]]]],
                            [store, i64, ['i64->ptr', e], 0, ['+', base, [shl, i, 12]]],
                            [store, i32, ['i64->ptr', e], 8, [trunc, i32, 4096]],
                            [store, i16, ['i64->ptr', e], 12, [trunc, i16, i]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    ['store-rel', i16, ['i64->ptr', st], 14, [trunc, i16, n]],
                    [memset, ['i64->ptr', reg], 0, 40],
                    [store, i64, ['i64->ptr', reg], 0, st],
                    [store, i32, ['i64->ptr', reg], 8, [trunc, i32, n]],
                    [store, i16, ['i64->ptr', reg], 12, [trunc, i16, 1]],
                    [
                        'if',
                        ['<', [call, "rt_acr_sys_io_uring_register", [load, i64, ['i64->ptr', r], 0], 22, reg, 1], 0],
                        [progn, ['sys-void', munmap, base, [shl, n, 12]], ['sys-void', munmap, st, 2105344], [ret, 0]]
                    ],
                    [store, i64, ['i64->ptr', r], 4072, base],
                    [store, i64, ['i64->ptr', r], 4080, n],
                    [store, i64, ['i64->ptr', r], 4088, 0],
                    [store, i64, ['i64->ptr', r], 4064, st],
                    [ret, n]
                ]
            ]
        ],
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
                    [es, i64, [load, i64, ['i64->ptr', r], 24]],
                    [st, i64, [load, i64, ['i64->ptr', r], 4064]]
                ],
                [
                    'if',
                    ['!=', st, 0],
                    [
                        'let',
                        [[reg, i64, ['ptr->i64', [alloca, 40]]]],
                        [memset, ['i64->ptr', reg], 0, 40],
                        [store, i16, ['i64->ptr', reg], 12, [trunc, i16, 1]],
                        [call, "rt_acr_sys_io_uring_register", [load, i64, ['i64->ptr', r], 0], 23, reg, 1],
                        [store, i64, ['i64->ptr', r], 4064, 0]
                    ]
                ],
                ['if', ['!=', es, 0], ['sys-void', munmap, es, [load, i64, ['i64->ptr', r], 48]]],
                [
                    'if',
                    ['and', ['!=', cq, 0], ['!=', cq, sq]],
                    ['sys-void', munmap, cq, [load, i64, ['i64->ptr', r], 40]]
                ],
                ['if', ['!=', sq, 0], ['sys-void', munmap, sq, [load, i64, ['i64->ptr', r], 32]]],
                ['sys-void', close, [load, i64, ['i64->ptr', r], 0]],
                [
                    'if',
                    ['!=', st, 0],
                    [
                        progn,
                        [
                            'sys-void',
                            munmap,
                            [load, i64, ['i64->ptr', r], 4072],
                            [shl, [load, i64, ['i64->ptr', r], 376], 12]
                        ],
                        ['sys-void', munmap, st, 2105344]
                    ]
                ],
                ['call-void', "rt_acr_uring_clear_queue", r],
                ['sys-void', munmap, r, 4096]
            ]
        ],
        [
            routine,
            "rt_acr_upb_recycle_locked",
            [[r, i64], [bid, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [ring, i64, [load, i64, ['i64->ptr', r], 4064]],
                    [tail, i64, [load, i64, ['i64->ptr', r], 4080]],
                    [e, i64, ['+', ring, [shl, ['and', tail, ['-', [load, i64, ['i64->ptr', r], 376], 1]], 4]]]
                ],
                [store, i64, ['i64->ptr', e], 0, ['+', [load, i64, ['i64->ptr', r], 4072], [shl, bid, 12]]],
                [store, i32, ['i64->ptr', e], 8, [trunc, i32, 4096]],
                [store, i16, ['i64->ptr', e], 12, [trunc, i16, bid]],
                ['set!', tail, ['and', ['+', tail, 1], 65535]],
                [store, i64, ['i64->ptr', r], 4080, tail],
                ['store-rel', i16, ['i64->ptr', ring], 14, [trunc, i16, tail]],
                [store, i64, ['i64->ptr', r], 344, ['+', [load, i64, ['i64->ptr', r], 344], 1]]
            ]
        ],
        [
            routine,
            "rt_acr_upb_ent",
            [[r, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, ['+', ['+', [load, i64, ['i64->ptr', r], 4064], 8192], [shl, fd, 5]]]
        ],
        [
            routine,
            "rt_acr_upb_pinned",
            [[sb, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['==', [load, i64, ['i64->ptr', sb], 64], 0], ['u>=', fd, 65536]], [ret, 0]],
            [
                'let',
                [[r, i64, [load, i64, ['i64->ptr', sb], 48]]],
                ['if', ['or', ['==', r, 0], ['==', [load, i64, ['i64->ptr', r], 4064], 0]], [ret, 0]],
                [
                    'let',
                    [[e, i64, [call, "rt_acr_upb_ent", r, fd]]],
                    [
                        ret,
                        [
                            'if',
                            [
                                '==',
                                [
                                    'or',
                                    ['or', [load, i64, ['i64->ptr', e], 0], [load, i64, ['i64->ptr', e], 8]],
                                    [load, i64, ['i64->ptr', e], 24]
                                ],
                                0
                            ],
                            0,
                            1
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Return the SQE and stash routines: SQE construction for both op kinds, ordered stash
%% append/drain, and the forget hook that discards a closing fd's state.
% local
xa_acr_upb_stash_routines() ->
    [
        [
            routine,
            "rt_acr_upb_sqe_locked",
            [[r, i64], [id, i64], [w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0], [ret, 0]],
            [
                'if',
                ['!=', ['and', id, 2305843009213693952], 0],
                [
                    progn,
                    [
                        'if',
                        ['!=', [load, i64, ['i64->ptr', [call, "rt_acr_upb_ent", r, ['-', ['and', id, 131071], 1]]], 0], id],
                        [ret, 1]
                    ],
                    [store, i64, ['i64->ptr', r], 192, ['+', [load, i64, ['i64->ptr', r], 192], 1]]
                ]
            ],
            [tailcall, "rt_acr_upb_put_sqe", r, id, w]
        ],
        [
            routine,
            "rt_acr_upb_put_sqe",
            [[r, i64], [id, i64], [w, i64]],
            '->',
            [i64],
            [attrs, noguard],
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
                    [ms, i64, ['if', ['!=', ['and', id, 2305843009213693952], 0], 1, 0]],
                    [st, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 64]]],
                    [tail, i64, [zext, i64, [load, i32, st, 0]]],
                    [slot, i64, ['and', tail, [load, i64, ['i64->ptr', r], 80]]],
                    [p, ptr, ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 24], [shl, slot, 6]]]]
                ],
                [
                    store,
                    i64,
                    p,
                    0,
                    ['or', ['if', ['!=', ms, 0], 204827, 26], [shl, ['-', ['and', id, 131071], 1], 32]]
                ],
                [store, i64, p, 8, 0],
                [store, i64, p, 16, ['if', ['!=', ms, 0], 0, [load, i64, ['i64->ptr', w], 184]]],
                [
                    store,
                    i64,
                    p,
                    24,
                    ['if', ['!=', ms, 0], 0, ['or', [load, i64, ['i64->ptr', w], 192], [shl, 16384, 32]]]
                ],
                [store, i64, p, 32, id],
                [store, i64, p, 40, ms],
                [store, i64, p, 48, 0],
                [store, i64, p, 56, 0],
                [
                    store,
                    i32,
                    ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 72], [shl, slot, 2]]],
                    0,
                    [trunc, i32, slot]
                ],
                ['store-rel', i32, st, 0, [trunc, i32, ['+', tail, 1]]],
                [
                    'let',
                    [[off, i64, ['if', ['!=', ms, 0], 320, 328]]],
                    [store, i64, ['i64->ptr', r], off, ['+', [load, i64, ['i64->ptr', r], off], 1]]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_upb_push_locked",
            [[r, i64], [e, i64], [bid, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [meta, i64, ['+', [load, i64, ['i64->ptr', r], 4064], 4096]],
                    [m, i64, ['+', meta, [shl, bid, 3]]],
                    [tail, i64, [zext, i64, [load, i32, ['i64->ptr', e], 12]]]
                ],
                [store, i32, ['i64->ptr', m], 0, [trunc, i32, 0]],
                [store, i32, ['i64->ptr', m], 4, [trunc, i32, n]],
                [
                    'if',
                    ['!=', tail, 0],
                    [store, i32, ['i64->ptr', ['+', meta, [shl, ['-', tail, 1], 3]]], 0, [trunc, i32, ['+', bid, 1]]],
                    [store, i32, ['i64->ptr', e], 8, [trunc, i32, ['+', bid, 1]]]
                ],
                [store, i32, ['i64->ptr', e], 12, [trunc, i32, ['+', bid, 1]]]
            ]
        ],
        [
            routine,
            "rt_acr_upb_take_locked",
            [[r, i64], [e, i64], [dst, i64], [max, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [got, i64, 0],
                    [meta, i64, ['+', [load, i64, ['i64->ptr', r], 4064], 4096]],
                    [base, i64, [load, i64, ['i64->ptr', r], 4072]]
                ],
                [
                    while,
                    ['and', ['<', got, max], ['!=', [load, i32, ['i64->ptr', e], 8], [trunc, i32, 0]]],
                    [
                        'let*',
                        [
                            [bid, i64, ['-', [zext, i64, [load, i32, ['i64->ptr', e], 8]], 1]],
                            [m, i64, ['+', meta, [shl, bid, 3]]],
                            [off, i64, [load, i64, ['i64->ptr', e], 16]],
                            [left, i64, ['-', [zext, i64, [load, i32, ['i64->ptr', m], 4]], off]],
                            [k, i64, ['if', ['>', left, ['-', max, got]], ['-', max, got], left]]
                        ],
                        [
                            'if',
                            ['>', k, 0],
                            [memcpy, ['i64->ptr', ['+', dst, got]], ['i64->ptr', ['+', ['+', base, [shl, bid, 12]], off]], k]
                        ],
                        ['set!', got, ['+', got, k]],
                        [
                            'if',
                            ['==', k, left],
                            [
                                progn,
                                [store, i32, ['i64->ptr', e], 8, [load, i32, ['i64->ptr', m], 0]],
                                [
                                    'if',
                                    ['==', [load, i32, ['i64->ptr', e], 8], [trunc, i32, 0]],
                                    [store, i32, ['i64->ptr', e], 12, [trunc, i32, 0]]
                                ],
                                [store, i64, ['i64->ptr', e], 16, 0],
                                ['call-void', "rt_acr_upb_recycle_locked", r, bid]
                            ],
                            [store, i64, ['i64->ptr', e], 16, ['+', off, k]]
                        ]
                    ]
                ],
                [ret, got]
            ]
        ],
        [
            routine,
            "rt_acr_upb_forget_locked",
            [[sb, i64], [r, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['==', [load, i64, ['i64->ptr', r], 4064], 0], ['u>=', fd, 65536]], [ret, 0]],
            [
                'let*',
                [
                    [e, i64, [call, "rt_acr_upb_ent", r, fd]],
                    [id, i64, [load, i64, ['i64->ptr', e], 0]],
                    [meta, i64, ['+', [load, i64, ['i64->ptr', r], 4064], 4096]]
                ],
                [
                    while,
                    ['!=', [load, i32, ['i64->ptr', e], 8], [trunc, i32, 0]],
                    [
                        'let',
                        [[bid, i64, ['-', [zext, i64, [load, i32, ['i64->ptr', e], 8]], 1]]],
                        [store, i32, ['i64->ptr', e], 8, [load, i32, ['i64->ptr', ['+', meta, [shl, bid, 3]]], 0]],
                        ['call-void', "rt_acr_upb_recycle_locked", r, bid]
                    ]
                ],
                [store, i64, ['i64->ptr', e], 0, 0],
                [store, i64, ['i64->ptr', e], 8, 0],
                [store, i64, ['i64->ptr', e], 16, 0],
                [store, i64, ['i64->ptr', e], 24, 0],
                [
                    'if',
                    ['!=', id, 0],
                    [
                        progn,
                        [store, i64, ['i64->ptr', r], 208, ['+', [load, i64, ['i64->ptr', r], 208], 1]],
                        [store, i64, ['i64->ptr', r], 360, ['+', [load, i64, ['i64->ptr', r], 360], 1]],
                        ['if', ['==', [call, "rt_acr_uring_cancel_token_locked", r, id], 0], [ret, 2]],
                        ['if', ['!=', [call, "rt_acr_uring_local_p", sb], 0], [ret, 1]],
                        [store, i64, ['i64->ptr', r], 248, ['+', [load, i64, ['i64->ptr', r], 248], 1]],
                        ['call-void', "rt_acr_uring_kick", sb]
                    ]
                ],
                [ret, 0]
            ]
        ]
    ].

%% Return the completion-side routines: multishot RECV and SEND CQE delivery, SEND
%% cancellation and ring teardown. Each keeps kernel-visible memory reserved until it is safe.
% local
xa_acr_upb_cqe_routines() ->
    [
        [
            routine,
            "rt_acr_upb_ms_cqe_locked",
            [[sb, i64], [r, i64], [id, i64], [res, i64], [flags, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [fd, i64, ['-', ['and', id, 131071], 1]],
                    [e, i64, [call, "rt_acr_upb_ent", r, fd]],
                    [bid, i64, ['and', [shr, flags, 16], 65535]],
                    [
                        buf,
                        i64,
                        [
                            'if',
                            [
                                'and',
                                ['!=', ['and', flags, 1], 0],
                                ['!=', res, -105],
                                ['u<', bid, [load, i64, ['i64->ptr', r], 376]]
                            ],
                            1,
                            0
                        ]
                    ]
                ],
                [
                    'if',
                    ['!=', buf, 0],
                    [store, i64, ['i64->ptr', r], 336, ['+', [load, i64, ['i64->ptr', r], 336], 1]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', e], 0], id],
                    [progn, ['if', ['!=', buf, 0], ['call-void', "rt_acr_upb_recycle_locked", r, bid]], [ret, wake0]]
                ],
                [
                    'if',
                    ['!=', buf, 0],
                    [
                        'if',
                        ['>', res, 0],
                        ['call-void', "rt_acr_upb_push_locked", r, e, bid, res],
                        ['call-void', "rt_acr_upb_recycle_locked", r, bid]
                    ]
                ],
                [
                    'if',
                    ['==', ['and', flags, 2], 0],
                    [
                        progn,
                        [store, i64, ['i64->ptr', e], 0, 0],
                        [
                            'if',
                            ['==', res, -105],
                            [store, i64, ['i64->ptr', r], 352, ['+', [load, i64, ['i64->ptr', r], 352], 1]]
                        ],
                        [
                            'if',
                            ['or', ['==', res, 0], ['and', ['<', res, 0], ['!=', res, -105], ['!=', res, -125]]],
                            [store, i64, ['i64->ptr', e], 24, ['if', ['==', res, 0], 1, res]]
                        ]
                    ]
                ],
                ['if', ['>', res, 0], [store, i64, ['i64->ptr', r], 272, 1]],
                [
                    'if',
                    ['!=', ['and', flags, 2], 0],
                    [store, i64, ['i64->ptr', r], 200, ['+', [load, i64, ['i64->ptr', r], 200], 1]]
                ],
                [tailcall, "rt_acr_upb_deliver_locked", sb, r, fd, wake0]
            ]
        ],
        [
            routine,
            "rt_acr_upb_deliver_locked",
            [[sb, i64], [r, i64], [fd, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[e, i64, [call, "rt_acr_upb_ent", r, fd]], [wake, i64, wake0]],
                [
                    'let-mv',
                    [[c0, i64], [noff, i64]],
                    [call, "rt_acr_reactor_fd_iter", ['+', sb, 24], fd],
                    [
                        'let',
                        [[w, i64, c0]],
                        [
                            while,
                            ['!=', w, 0],
                            [
                                'let',
                                [[n, i64, [load, i64, ['i64->ptr', ['+', w, noff]], 0]]],
                                [
                                    'if',
                                    ['==', [load, i64, ['i64->ptr', w], 112], 4],
                                    [
                                        'let',
                                        [
                                            [
                                                rc,
                                                i64,
                                                [
                                                    call,
                                                    "rt_acr_upb_take_locked",
                                                    r,
                                                    e,
                                                    [load, i64, ['i64->ptr', w], 184],
                                                    [load, i64, ['i64->ptr', w], 192]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', rc, 0],
                                            [
                                                'let',
                                                [['end', i64, [load, i64, ['i64->ptr', e], 24]]],
                                                [store, i64, ['i64->ptr', e], 24, 0],
                                                [
                                                    'set!',
                                                    rc,
                                                    [
                                                        'if',
                                                        ['==', 'end', 1],
                                                        -2000,
                                                        ['if', ['!=', 'end', 0], 'end', ['if', ['==', [load, i64, ['i64->ptr', e], 0], 0], -105, 0]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['if', ['==', rc, 0], [ret, wake]],
                                        ['call-void', "rt_acr_reactor_unlink_locked", ['+', sb, 24], w],
                                        [store, i64, ['i64->ptr', w], 48, rc],
                                        [store, i64, ['i64->ptr', w], 0, wake],
                                        ['set!', wake, w]
                                    ]
                                ],
                                ['set!', w, n]
                            ]
                        ]
                    ]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_upb_find_locked",
            [[whd, i64], [r, i64], [fd, i64], [id, i64]],
            '->',
            [i64],
            [attrs, noguard],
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
                        [
                            'if',
                            ['and', ['==', [load, i64, ['i64->ptr', w], 104], id], ['==', [load, i64, ['i64->ptr', w], 112], 3]],
                            [ret, w]
                        ],
                        ['set!', w, [load, i64, ['i64->ptr', ['+', w, noff]], 0]]
                    ]
                ]
            ],
            [
                'let',
                [[slot, i64, ['+', r, 4088]]],
                [
                    while,
                    ['!=', [load, i64, ['i64->ptr', slot], 0], 0],
                    [
                        'let',
                        [[w, i64, [load, i64, ['i64->ptr', slot], 0]]],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', w], 104], id],
                            [progn, [store, i64, ['i64->ptr', slot], 0, [load, i64, ['i64->ptr', w], 0]], [ret, ['-', 0, w]]]
                        ],
                        ['set!', slot, w]
                    ]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_upb_cqe_locked",
            [[sb, i64], [r, i64], [id, i64], [res, i64], [flags, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', [load, i64, ['i64->ptr', r], 4064], 0], [ret, wake0]],
            [
                'if',
                ['!=', ['and', id, 2305843009213693952], 0],
                [tailcall, "rt_acr_upb_ms_cqe_locked", sb, r, id, res, flags, wake0]
            ],
            [store, i64, ['i64->ptr', r], 368, ['-', [load, i64, ['i64->ptr', r], 368], 1]],
            [
                'let*',
                [
                    [whd, i64, ['+', sb, 24]],
                    [w0, i64, [call, "rt_acr_upb_find_locked", whd, r, ['-', ['and', id, 131071], 1], id]],
                    [w, i64, ['if', ['<', w0, 0], ['-', 0, w0], w0]]
                ],
                ['if', ['==', w, 0], [ret, wake0]],
                ['if', ['>', w0, 0], ['call-void', "rt_acr_reactor_unlink_locked", whd, w]],
                [store, i64, ['i64->ptr', w], 48, ['if', ['and', ['<', w0, 0], ['<=', res, 0]], -125, res]],
                [store, i64, ['i64->ptr', w], 176, flags],
                [store, i64, ['i64->ptr', w], 0, wake0],
                [ret, w]
            ]
        ]
    ].

%% Return the cancellation and teardown routines: reserved-waiter cancellation (oneshot ADDs and SEND
%% ops), ring retirement, and the test counters. None releases memory the kernel may still touch.
% local
xa_acr_upb_cancel_routines() ->
    [
        [
            routine,
            "rt_acr_uring_cancel_locked",
            [[sb, i64], [w, i64], [res, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['==', [load, i64, ['i64->ptr', w], 112], 3],
                [progn, ['call-void', "rt_acr_upb_cancel_locked", sb, w, res], [ret]]
            ],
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
            "rt_acr_upb_cancel_locked",
            [[sb, i64], [w, i64], [res, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[r, i64, [load, i64, ['i64->ptr', sb], 48]]],
                ['if', ['==', r, 0], [ret]],
                [store, i64, ['i64->ptr', w], 160, 1],
                [store, i64, ['i64->ptr', w], 168, res],
                [store, i64, ['i64->ptr', w], 0, [load, i64, ['i64->ptr', r], 4088]],
                [store, i64, ['i64->ptr', r], 4088, w],
                [store, i64, ['i64->ptr', r], 360, ['+', [load, i64, ['i64->ptr', r], 360], 1]],
                [call, "rt_acr_uring_cancel_token_locked", r, [load, i64, ['i64->ptr', w], 104]],
                ['if', ['==', [call, "rt_acr_uring_local_p", sb], 0], ['call-void', "rt_acr_uring_kick", sb]]
            ]
        ],
        [
            routine,
            "rt_acr_upb_retire_locked",
            [[sb, i64], [r, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', [load, i64, ['i64->ptr', r], 4064], 0], [ret, wake0]],
            [
                'let*',
                [
                    [whd, i64, ['+', sb, 24]],
                    [wake, i64, [call, "rt_acr_uring_harvest_locked", sb, r, wake0]],
                    [w, i64, [load, i64, ['i64->ptr', whd], 0]]
                ],
                [
                    while,
                    ['!=', w, 0],
                    [
                        'let',
                        [[n, i64, [load, i64, ['i64->ptr', w], 0]]],
                        [
                            'if',
                            ['>=', [load, i64, ['i64->ptr', w], 112], 3],
                            [
                                'let*',
                                [
                                    [e, i64, [call, "rt_acr_upb_ent", r, [load, i64, ['i64->ptr', w], 16]]],
                                    [
                                        got,
                                        i64,
                                        [
                                            'if',
                                            ['==', [load, i64, ['i64->ptr', w], 112], 3],
                                            0,
                                            [
                                                call,
                                                "rt_acr_upb_take_locked",
                                                r,
                                                e,
                                                [load, i64, ['i64->ptr', w], 184],
                                                [load, i64, ['i64->ptr', w], 192]
                                            ]
                                        ]
                                    ],
                                    [
                                        'end',
                                        i64,
                                        [
                                            'if',
                                            ['or', ['>', got, 0], ['==', [load, i64, ['i64->ptr', w], 112], 3]],
                                            0,
                                            [load, i64, ['i64->ptr', e], 24]
                                        ]
                                    ]
                                ],
                                ['if', ['!=', 'end', 0], [store, i64, ['i64->ptr', e], 24, 0]],
                                ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                                [
                                    store,
                                    i64,
                                    ['i64->ptr', w],
                                    48,
                                    ['if', ['>', got, 0], got, ['if', ['==', 'end', 1], -2000, ['if', ['!=', 'end', 0], 'end', -1000]]]
                                ],
                                [store, i64, ['i64->ptr', w], 0, wake],
                                ['set!', wake, w]
                            ]
                        ],
                        ['set!', w, n]
                    ]
                ],
                ['set!', w, [load, i64, ['i64->ptr', r], 4088]],
                [
                    while,
                    ['!=', w, 0],
                    [
                        'let',
                        [[n, i64, [load, i64, ['i64->ptr', w], 0]]],
                        [store, i64, ['i64->ptr', w], 48, -125],
                        [store, i64, ['i64->ptr', w], 0, wake],
                        ['set!', wake, w],
                        ['set!', w, n]
                    ]
                ],
                [store, i64, ['i64->ptr', r], 4088, 0],
                [store, i64, ['i64->ptr', r], 368, 0],
                ['call-void', "rt_acr_upb_spill_all_locked", r],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_upb_test_stat",
            [[which, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', which, 16], [tailcall, "rt_acr_uring_test_stat", which]],
            [
                'if',
                ['==', which, 25],
                [ret, ['and', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_pbuf_on"]], 0], 65535]]
            ],
            [
                'if',
                [
                    'or',
                    ['u>', which, 26],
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
                                ['and', ['==', which, 26], ['!=', r, 0], ['>', [load, i64, ['i64->ptr', r], 160], 0]],
                                [
                                    progn,
                                    ['store-rel', i64, ['i64->ptr', r], 216, 1],
                                    ['call-void', "rt_acr_uring_kick", sb],
                                    ['set!', n, ['+', n, 1]]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['<', which, 26], ['!=', r, 0], ['!=', [load, i64, ['i64->ptr', r], 4064], 0]],
                                [
                                    'set!',
                                    n,
                                    [
                                        '+',
                                        n,
                                        ['if', ['==', which, 16], 1, [load, i64, ['i64->ptr', r], ['+', 320, [shl, ['-', which, 17], 3]]]]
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
        ]
    ].

%% Return the actor-side routines: routing, parking a reader or SEND waiter and the read
%% hook. Every exit before a kernel op exists leaves the socket untouched for epoll.
% local
xa_acr_upb_op_routines() ->
    [
        [
            routine,
            "rt_acr_upb_begin",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>=', fd, 65536], [ret, 0]],
            ['call-void', "rt_acr_reactor_ensure"],
            [
                'let',
                [[sb, i64, [call, "rt_acr_reactor_lock_route", fd, 1]]],
                [
                    'if',
                    ['==', [call, "rt_acr_uring_local_p", sb], 0],
                    [
                        progn,
                        ['if', ['!=', [call, "rt_acr_upb_pinned", sb, fd], 0], [ret, sb]],
                        ['call-void', "rt_spin_unlock", sb],
                        [ret, 0]
                    ]
                ],
                [
                    'let',
                    [[r, i64, [load, i64, ['i64->ptr', sb], 48]]],
                    [
                        'if',
                        [
                            'or',
                            ['==', r, 0],
                            ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                            ['==', [load, i64, ['i64->ptr', r], 232], 0],
                            ['==', ['and', [load, i64, ['i64->ptr', r], 240], 8192], 0]
                        ],
                        [
                            progn,
                            ['if', ['and', ['!=', r, 0], ['!=', [call, "rt_acr_upb_pinned", sb, fd], 0]], [ret, sb]],
                            ['call-void', "rt_spin_unlock", sb],
                            [ret, 0]
                        ]
                    ],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', r], 376], 0],
                        [
                            'let',
                            [[n, i64, [call, "rt_acr_upb_setup", r]]],
                            [store, i64, ['i64->ptr', r], 376, ['if', ['==', n, 0], -1, n]]
                        ]
                    ],
                    [
                        'if',
                        ['<=', [load, i64, ['i64->ptr', r], 376], 0],
                        [progn, ['call-void', "rt_spin_unlock", sb], [ret, 0]]
                    ],
                    [ret, ['or', sb, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_park",
            [[sb, i64], [w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [r, i64, [load, i64, ['i64->ptr', sb], 48]],
                    [act, i64, [load, i64, ['i64->ptr', w], 40]],
                    [dl, i64, [load, i64, ['i64->ptr', w], 32]],
                    [op, i64, ['if', ['==', [load, i64, ['i64->ptr', w], 112], 3], 1, 0]]
                ],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2],
                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -4]]
                ],
                [
                    'if',
                    ['==', [call, "rt_acr_tcp_fd_live_p", ['-', [load, i64, ['i64->ptr', w], 64], 1]], 0],
                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -9]]
                ],
                [store, i64, ['i64->ptr', w], 48, 0],
                [store, i64, ['i64->ptr', w], 56, 0],
                [store, i64, ['i64->ptr', w], 72, 0],
                [store, i64, ['i64->ptr', w], 80, 0],
                [store, i64, ['i64->ptr', w], 88, 0],
                [store, i64, ['i64->ptr', w], 104, 0],
                [store, i64, ['i64->ptr', w], 160, 0],
                [
                    'if',
                    ['!=', op, 0],
                    [
                        'let',
                        [[tok, i64, [call, "rt_acr_upb_token_locked", r, [load, i64, ['i64->ptr', w], 16], 0]]],
                        ['if', ['==', tok, 0], [progn, ['call-void', "rt_spin_unlock", sb], [ret, -1000]]],
                        [store, i64, ['i64->ptr', w], 104, tok]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', act], 216, 0],
                [
                    'if',
                    ['and', ['!=', dl, 0], ['<', [call, "rt_acr_reactor_heap_push", sb, w], 0]],
                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -12]]
                ],
                [
                    'if',
                    [
                        'and',
                        ['!=', op, 0],
                        ['==', [call, "rt_acr_uring_enqueue_locked", r, [load, i64, ['i64->ptr', w], 104], w], 0]
                    ],
                    [
                        progn,
                        ['call-void', "rt_acr_reactor_heap_remove", sb, w],
                        ['call-void', "rt_spin_unlock", sb],
                        [ret, -1000]
                    ]
                ],
                ['call-void', "rt_acr_reactor_link_locked", ['+', sb, 24], w],
                [
                    'if',
                    ['!=', op, 0],
                    [store, i64, ['i64->ptr', r], 368, ['+', [load, i64, ['i64->ptr', r], 368], 1]]
                ],
                ['call-void', "rt_acr_reactor_publish_wait", sb, [load, i64, ['i64->ptr', sb], 64], dl, 2],
                ['call-void', "rt_acr_park_wait_io", act],
                [
                    while,
                    ['==', ['load-acq', i64, ['i64->ptr', w], 56], 0],
                    ['call-void', "rt_acr_park_wait_io", act]
                ],
                [ret, [load, i64, ['i64->ptr', w], 48]]
            ]
        ],
        [
            routine,
            "rt_acr_upb_token_locked",
            [[r, i64], [fd, i64], [ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[gen, i64, ['+', [load, i64, ['i64->ptr', r], 128], 1]]],
                ['if', ['>=', gen, 17592186044416], [progn, ['store-rel', i64, ['i64->ptr', r], 216, 1], [ret, 0]]],
                [store, i64, ['i64->ptr', r], 128, gen],
                [
                    ret,
                    [
                        'or',
                        ['or', ['or', 4611686018427387904, ['if', ['!=', ms, 0], 2305843009213693952, 0]], [shl, gen, 17]],
                        ['+', fd, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_stream_p",
            [[th, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]]],
                [
                    ret,
                    [
                        'if',
                        [
                            'and',
                            ['!=', tbl, 0],
                            ['==', [load, i64, ['i64->ptr', ['+', tbl, [shl, ['and', th, 4095], 6]]], 24], 1]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_fill",
            [[w, i64], [fd, i64], [th, i64], [op, i64], [rel, i64], [dl, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[act, i64, [call, "rt_acr_current_actor"]]],
                [store, i64, ['i64->ptr', w], 16, fd],
                [store, i64, ['i64->ptr', w], 24, ['if', ['==', op, 27], 1, 4]],
                [store, i64, ['i64->ptr', w], 32, ['if', ['!=', rel, 0], 1, dl]],
                [store, i64, ['i64->ptr', w], 40, act],
                [store, i64, ['i64->ptr', w], 64, ['+', th, 1]],
                [store, i64, ['i64->ptr', w], 112, ['if', ['==', op, 27], 4, 3]],
                [store, i64, ['i64->ptr', w], 144, rel],
                [store, i64, ['i64->ptr', w], 152, op],
                [store, i64, ['i64->ptr', w], 168, 0],
                [store, i64, ['i64->ptr', w], 176, 0]
            ]
        ]
    ].

%% Return the read routines: stash drain or RECV arm and park under the home shard lock, and the
%% rt_acr_tcp_read hook that turns the result into an Alien string or hands over to epoll.
% local
xa_acr_upb_read_routines() ->
    [
        [
            routine,
            "rt_acr_upb_unlock_wake",
            [[sb, i64], [wake, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_spin_unlock", sb],
            ['if', ['!=', wake, 0], ['call-void', "rt_acr_reactor_wake_list", wake]]
        ],
        [
            routine,
            "rt_acr_upb_recv_locked",
            [[sb, i64], [w, i64], [fd, i64], [local, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [r, i64, [load, i64, ['i64->ptr', sb], 48]],
                    [e, i64, [call, "rt_acr_upb_ent", r, fd]],
                    [detach, i64, [load, i64, ['i64->ptr', w], 168]],
                    [
                        wk,
                        i64,
                        [
                            'if',
                            [
                                'and',
                                ['==', [load, i64, ['i64->ptr', w], 32], -1],
                                ['!=', local, 0],
                                ['!=', [load, i64, ['i64->ptr', e], 0], 0],
                                ['==', [load, i32, ['i64->ptr', e], 8], [trunc, i32, 0]],
                                ['!=', [call, "rt_acr_uring_cq_ready", r], 0]
                            ],
                            [call, "rt_acr_uring_harvest_locked", sb, r, 0],
                            0
                        ]
                    ],
                    [
                        got,
                        i64,
                        [
                            call,
                            "rt_acr_upb_take_locked",
                            r,
                            e,
                            [load, i64, ['i64->ptr', w], 184],
                            [load, i64, ['i64->ptr', w], 192]
                        ]
                    ]
                ],
                ['if', ['>', got, 0], [progn, ['call-void', "rt_acr_upb_unlock_wake", sb, wk], [ret, got]]],
                [
                    'let',
                    [['end', i64, [load, i64, ['i64->ptr', e], 24]]],
                    [
                        'if',
                        ['!=', 'end', 0],
                        [
                            progn,
                            [store, i64, ['i64->ptr', e], 24, 0],
                            ['call-void', "rt_acr_upb_unlock_wake", sb, wk],
                            [ret, ['if', ['==', 'end', 1], -2000, 'end']]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', w], 32], -1],
                    [
                        progn,
                        ['call-void', "rt_acr_upb_unlock_wake", sb, wk],
                        [ret, ['if', ['==', [load, i64, ['i64->ptr', e], 0], 0], -1000, -11]]
                    ]
                ],
                [
                    'if',
                    ['and', ['!=', detach, 0], ['==', [load, i64, ['i64->ptr', e], 0], 0]],
                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -1000]]
                ],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', e], 0], 0],
                    [
                        'let',
                        [
                            [tok, i64, ['if', ['==', local, 0], 0, [call, "rt_acr_upb_token_locked", r, fd, 1]]],
                            [sp, i64, [call, "rt_acr_reactor_fdst_ptr", fd]]
                        ],
                        [
                            'if',
                            ['or', ['==', tok, 0], ['==', [call, "rt_acr_uring_enqueue_locked", r, tok, 0], 0]],
                            [progn, ['call-void', "rt_spin_unlock", sb], [ret, -1000]]
                        ],
                        [store, i64, ['i64->ptr', e], 0, tok],
                        [
                            'if',
                            [
                                'and',
                                ['!=', [load, i64, ['i64->ptr', sp], 24], 0],
                                ['==', [load, i64, ['i64->ptr', [call, "rt_acr_reactor_fdwt_ptr", fd]], 0], 0]
                            ],
                            [
                                'let',
                                [[wid, i64, [load, i64, ['i64->ptr', sp], 24]], [armed, i64, [load, i64, ['i64->ptr', sp], 48]]],
                                ['call-void', "rt_acr_uring_unwatch_locked", r, sp],
                                ['if', ['!=', armed, 0], [call, "rt_acr_uring_cancel_token_locked", r, wid]]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['or', ['==', local, 0], ['!=', detach, 0]],
                    [
                        progn,
                        [call, "rt_acr_uring_cancel_token_locked", r, [load, i64, ['i64->ptr', e], 0]],
                        ['if', ['==', local, 0], ['call-void', "rt_acr_uring_kick", sb]]
                    ]
                ],
                [tailcall, "rt_acr_upb_park", sb, w]
            ]
        ],
        [
            routine,
            "rt_acr_upb_ring_read",
            [[sbl, i64], [w, i64], [fd, i64], [th, i64], [stg, i64], [max_b, i64], [tmo_ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [
                        rel,
                        i64,
                        ['if', ['>', tmo_ms, 0], ['*', ['if', ['>', tmo_ms, 86400000], 86400000, tmo_ms], 1000000], 0]
                    ]
                ],
                ['call-void', "rt_acr_upb_fill", w, fd, th, 27, rel, 0],
                [store, i64, ['i64->ptr', w], 184, stg],
                [store, i64, ['i64->ptr', w], 192, ['if', ['>', max_b, 4096], 4096, max_b]],
                ['if', ['==', tmo_ms, 0], [store, i64, ['i64->ptr', w], 32, -1]],
                [
                    'if',
                    ['and', ['==', ['and', sbl, 1], 0], ['!=', rel, 0]],
                    [
                        'let',
                        [[now, i64, [call, "rt_w1s_now_ns"]]],
                        [store, i64, ['i64->ptr', w], 144, 0],
                        [store, i64, ['i64->ptr', w], 32, ['if', ['<', now, 0], 1, ['+', now, rel]]]
                    ]
                ],
                [tailcall, "rt_acr_upb_recv_locked", ['and', sbl, -2], w, fd, ['and', sbl, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_upb_read_result",
            [[th, i64], [rc0, i64], [stg, i64]],
            '->',
            [val],
            [
                'let',
                [
                    [rc, i64, rc0],
                    [
                        tslot,
                        i64,
                        [
                            '+',
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                            [shl, ['and', th, 4095], 6]
                        ]
                    ]
                ],
                [
                    'if',
                    ['and', ['==', rc, -2000], ['!=', ['and', ['load-acq', i64, ['i64->ptr', tslot], 8], 131072], 0]],
                    ['set!', rc, -1]
                ],
                ['call-void', "rt_acr_tcp_fd_put", th],
                ['if', ['==', rc, -2000], [ret, [data, "acr_d_reactor_empty"]]],
                ['if', ['<=', rc, 0], [ret, [nil]]],
                ['let', [[out, val, [call, "rt_w1s_str_from_buf", stg, rc]]], [ret, out]]
            ]
        ],
        [
            routine,
            "rt_acr_upb_read",
            [[th, i64], [fd, i64], [max_b, i64], [tmo_ms, i64]],
            '->',
            [val],
            [
                'if',
                [
                    'or',
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_pbuf_on"]], 0], 0],
                    ['==', [call, "rt_acr_upb_stream_p", th], 0]
                ],
                [ret, ['fix-word', 0]]
            ],
            [
                'let*',
                [
                    [stg, i64, ['ptr->i64', [alloca, 4096]]],
                    [
                        tslot,
                        i64,
                        [
                            '+',
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                            [shl, ['and', th, 4095], 6]
                        ]
                    ],
                    [rc, i64, [call, "rt_acr_upb_spill_take", th, stg, ['if', ['>', max_b, 4096], 4096, max_b]]]
                ],
                ['if', ['!=', rc, 0], ['let', [[v, val, [call, "rt_acr_upb_read_result", th, rc, stg]]], [ret, v]]],
                [
                    'let',
                    [[sbl, i64, [call, "rt_acr_upb_begin", fd]]],
                    [
                        'if',
                        ['!=', sbl, 0],
                        [
                            'let',
                            [[w, i64, ['ptr->i64', [alloca, 208]]]],
                            [store, i64, ['i64->ptr', tslot], 16, 0],
                            ['set!', rc, [call, "rt_acr_upb_ring_read", sbl, w, fd, th, stg, max_b, tmo_ms]],
                            [
                                'if',
                                ['and', ['!=', rc, -1000], ['!=', rc, -105]],
                                ['let', [[v, val, [call, "rt_acr_upb_read_result", th, rc, stg]]], [ret, v]]
                            ]
                        ]
                    ],
                    ['set!', rc, [call, "rt_acr_upb_spill_take", th, stg, ['if', ['>', max_b, 4096], 4096, max_b]]],
                    ['if', ['!=', rc, 0], ['let', [[v, val, [call, "rt_acr_upb_read_result", th, rc, stg]]], [ret, v]]],
                    [ret, ['fix-word', 0]]
                ]
            ]
        ]
    ].

%% Return the spill routines: a retired ring hands every undelivered stash and end to its handle's
%% slot +32 so the next read (or splice) of that handle consumes them before the socket.
% local
xa_acr_upb_spill_routines() ->
    [
        [
            routine,
            "rt_acr_upb_spill_all_locked",
            [[r, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]], [i, i64, 0]],
                ['if', ['or', ['==', tbl, 0], ['==', [load, i64, ['i64->ptr', r], 4064], 0]], [ret]],
                [
                    while,
                    ['<', i, 4096],
                    [
                        'let*',
                        [
                            [ep, i64, ['+', tbl, [shl, i, 6]]],
                            [fd, i64, ['-', ['and', ['load-acq', i64, ['i64->ptr', ep], 8], 131071], 1]]
                        ],
                        [
                            'if',
                            ['>=', fd, 0],
                            [
                                'let',
                                [[e, i64, [call, "rt_acr_upb_ent", r, fd]]],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['!=', [load, i32, ['i64->ptr', e], 8], [trunc, i32, 0]],
                                        ['!=', [load, i64, ['i64->ptr', e], 24], 0]
                                    ],
                                    ['call-void', "rt_acr_upb_spill_put_locked", r, e, i, fd]
                                ]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_spill_put_locked",
            [[r, i64], [e, i64], [i, i64], [fd, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [meta, i64, ['+', [load, i64, ['i64->ptr', r], 4064], 4096]],
                    [bid, i64, [zext, i64, [load, i32, ['i64->ptr', e], 8]]],
                    [n, i64, ['-', 0, [load, i64, ['i64->ptr', e], 16]]],
                    [ep, i64, ['+', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0], [shl, i, 6]]],
                    [lk, i64, [call, "rt_acr_tcp_fd_lock_ptr", i]],
                    ['end', i64, [load, i64, ['i64->ptr', e], 24]]
                ],
                [
                    while,
                    ['!=', bid, 0],
                    [
                        'set!',
                        n,
                        ['+', n, [zext, i64, [load, i32, ['i64->ptr', ['+', meta, [shl, ['-', bid, 1], 3]]], 4]]]
                    ],
                    ['set!', bid, [zext, i64, [load, i32, ['i64->ptr', ['+', meta, [shl, ['-', bid, 1], 3]]], 0]]]
                ],
                ['call-void', "rt_spin_lock", lk],
                [
                    'if',
                    ['!=', ['and', [load, i64, ['i64->ptr', ep], 8], 131071], ['+', fd, 1]],
                    [progn, ['call-void', "rt_spin_unlock", lk], [ret]]
                ],
                [
                    'let*',
                    [
                        [old, i64, [load, i64, ['i64->ptr', ep], 32]],
                        [
                            olen,
                            i64,
                            [
                                'if',
                                ['u>', old, 1],
                                ['-', [load, i64, ['i64->ptr', old], 8], [load, i64, ['i64->ptr', old], 16]],
                                0
                            ]
                        ],
                        [sz, i64, ['and', ['+', ['+', n, olen], 4127], -4096]],
                        [p, i64, ['if', ['==', old, 1], 0, [sys, mmap, 0, sz, 3, 34, -1, 0]]]
                    ],
                    [
                        'if',
                        ['or', ['<=', p, 0], ['u>', p, -4096]],
                        [progn, ['store-rel', i64, ['i64->ptr', ep], 32, 1], ['set!', p, 0]],
                        [
                            progn,
                            [store, i64, ['i64->ptr', p], 0, sz],
                            [store, i64, ['i64->ptr', p], 8, ['+', n, olen]],
                            [store, i64, ['i64->ptr', p], 16, 0],
                            [
                                store,
                                i64,
                                ['i64->ptr', p],
                                24,
                                ['if', ['!=', 'end', 0], 'end', ['if', ['u>', old, 1], [load, i64, ['i64->ptr', old], 24], 0]]
                            ],
                            [
                                'if',
                                ['>', olen, 0],
                                [
                                    memcpy,
                                    ['i64->ptr', ['+', p, 32]],
                                    ['i64->ptr', ['+', ['+', old, 32], [load, i64, ['i64->ptr', old], 16]]],
                                    olen
                                ]
                            ],
                            [call, "rt_acr_upb_take_locked", r, e, ['+', ['+', p, 32], olen], n],
                            ['store-rel', i64, ['i64->ptr', ep], 32, p]
                        ]
                    ],
                    [store, i64, ['i64->ptr', e], 24, 0],
                    ['call-void', "rt_spin_unlock", lk],
                    ['if', ['u>', old, 1], ['sys-void', munmap, old, [load, i64, ['i64->ptr', old], 0]]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_spill_take",
            [[th, i64], [dst, i64], [max, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [
                        ep,
                        i64,
                        [
                            '+',
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                            [shl, ['and', th, 4095], 6]
                        ]
                    ]
                ],
                ['if', ['==', ['load-acq', i64, ['i64->ptr', ep], 32], 0], [ret, 0]],
                [
                    'let',
                    [[lk, i64, [call, "rt_acr_tcp_fd_lock_ptr", th]], [rc, i64, 0], [dead, i64, 0]],
                    ['call-void', "rt_spin_lock", lk],
                    [
                        'let',
                        [[p, i64, [load, i64, ['i64->ptr', ep], 32]]],
                        ['if', ['==', p, 1], ['set!', rc, -5]],
                        [
                            'if',
                            ['u>', p, 1],
                            [
                                'let*',
                                [
                                    [off, i64, [load, i64, ['i64->ptr', p], 16]],
                                    [left, i64, ['-', [load, i64, ['i64->ptr', p], 8], off]],
                                    [k, i64, ['if', ['>', left, max], max, left]],
                                    ['end', i64, [load, i64, ['i64->ptr', p], 24]]
                                ],
                                ['if', ['>', k, 0], [memcpy, ['i64->ptr', dst], ['i64->ptr', ['+', ['+', p, 32], off]], k]],
                                [store, i64, ['i64->ptr', p], 16, ['+', off, k]],
                                ['set!', rc, ['if', ['>', k, 0], k, ['if', ['==', 'end', 1], -2000, 'end']]],
                                [
                                    'if',
                                    ['or', ['==', k, 0], ['and', ['==', k, left], ['==', 'end', 0]]],
                                    [progn, ['store-rel', i64, ['i64->ptr', ep], 32, 0], ['set!', dead, p]]
                                ]
                            ]
                        ]
                    ],
                    ['call-void', "rt_spin_unlock", lk],
                    ['if', ['!=', dead, 0], ['sys-void', munmap, dead, [load, i64, ['i64->ptr', dead], 0]]],
                    [ret, rc]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_spill_drop",
            [[ep, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[p, i64, [load, i64, ['i64->ptr', ep], 32]]],
                [store, i64, ['i64->ptr', ep], 32, 0],
                [store, i64, ['i64->ptr', ep], 40, 0],
                ['if', ['u>', p, 1], ['sys-void', munmap, p, [load, i64, ['i64->ptr', p], 0]]]
            ]
        ]
    ].

%% Return the splice routines: rt_acr_tcp_xfer op 2's relay, which first hands the source's
%% completion-path bytes over and disarms its RECV so splice(2) never skips or races them.
% local
xa_acr_upb_splice_routines() ->
    [
        [
            routine,
            "rt_acr_upb_relay",
            [[th, i64], [fd, i64], [sh, i64], [stg, i64], [n, i64], [stp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[off, i64, 0], [tmo_ms, i64, [load, i64, ['i64->ptr', stp], 0]]],
                [
                    while,
                    ['<', off, n],
                    [
                        'let',
                        [[rc, i64, [sys, sendto, fd, ['+', stg, off], ['-', n, off], 16448, 0, 0]]],
                        ['if', ['==', rc, -4], [continue]],
                        [
                            'if',
                            ['==', rc, -11],
                            [
                                progn,
                                ['if', ['==', tmo_ms, 0], [ret, 0]],
                                [
                                    'let-mv',
                                    [[wr, i64], [d2, i64]],
                                    [
                                        call,
                                        "rt_acr_reactor_wait_op",
                                        fd,
                                        4,
                                        [load, i64, ['i64->ptr', stp], 8],
                                        tmo_ms,
                                        ['+', th, 1],
                                        ['+', sh, 1]
                                    ],
                                    [store, i64, ['i64->ptr', stp], 8, d2],
                                    ['if', ['<=', wr, 0], [ret, 0]]
                                ],
                                [continue]
                            ]
                        ],
                        ['if', ['<=', rc, 0], [ret, 0]],
                        ['set!', off, ['+', off, rc]]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_upb_detach_read",
            [[sh, i64], [sfd, i64], [w, i64], [stg, i64], [want, i64], [stp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[sbl, i64, [call, "rt_acr_upb_begin", sfd]], [dl, i64, [load, i64, ['i64->ptr', stp], 8]]],
                ['if', ['==', sbl, 0], [ret, -1000]],
                ['call-void', "rt_acr_upb_fill", w, sfd, sh, 27, 0, ['if', ['<', dl, 0], 0, dl]],
                [store, i64, ['i64->ptr', w], 168, 1],
                [store, i64, ['i64->ptr', w], 184, stg],
                [store, i64, ['i64->ptr', w], 192, want],
                ['if', ['==', [load, i64, ['i64->ptr', stp], 0], 0], [store, i64, ['i64->ptr', w], 32, -1]],
                [tailcall, "rt_acr_upb_recv_locked", ['and', sbl, -2], w, sfd, ['and', sbl, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_upb_splice_pre",
            [[th, i64], [fd, i64], [sh, i64], [sfd, i64], [cnt, i64], [stp, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'if',
                [
                    'or',
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_pbuf_on"]], 0], 0],
                    ['==', [call, "rt_acr_upb_stream_p", sh], 0]
                ],
                [ret, 0, 0]
            ],
            [
                'let',
                [
                    [w, i64, ['ptr->i64', [alloca, 208]]],
                    [stg, i64, ['ptr->i64', [alloca, 4096]]],
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [
                        ep,
                        i64,
                        [
                            '+',
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                            [shl, ['and', sh, 4095], 6]
                        ]
                    ],
                    [tot, i64, 0]
                ],
                [
                    while,
                    ['or', ['<', cnt, 0], ['<', tot, cnt]],
                    ['if', ['==', [call, "rt_acr_xfer_live", act, [load, i64, ['i64->ptr', stp], 8]], 0], [ret, tot, 2]],
                    [
                        'let*',
                        [
                            [want, i64, ['if', ['or', ['<', cnt, 0], ['>', ['-', cnt, tot], 4096]], 4096, ['-', cnt, tot]]],
                            [sp, i64, [call, "rt_acr_upb_spill_take", sh, stg, want]],
                            [rc, i64, ['if', ['!=', sp, 0], sp, [call, "rt_acr_upb_detach_read", sh, sfd, w, stg, want, stp]]]
                        ],
                        [
                            'if',
                            ['or', ['==', rc, -1000], ['==', rc, -105]],
                            [progn, ['if', ['==', ['load-acq', i64, ['i64->ptr', ep], 32], 0], [ret, tot, 0]], [continue]]
                        ],
                        [
                            'if',
                            ['==', rc, -2000],
                            [
                                ret,
                                tot,
                                [
                                    'if',
                                    ['or', ['==', [call, "rt_acr_tcp_fd_live_p", sh], 0], ['==', [call, "rt_acr_tcp_fd_live_p", th], 0]],
                                    2,
                                    1
                                ]
                            ]
                        ],
                        ['if', ['<=', rc, 0], [ret, tot, 2]],
                        ['if', ['==', [call, "rt_acr_upb_relay", th, fd, sh, stg, rc, stp], 0], [ret, tot, 2]],
                        ['set!', tot, ['+', tot, rc]]
                    ]
                ],
                [ret, tot, 1]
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
                'let',
                [[stp, i64, ['ptr->i64', [alloca, 24]]], [dl, i64, [call, "rt_acr_xfer_deadline", tmo_ms]]],
                [store, i64, ['i64->ptr', stp], 0, tmo_ms],
                [store, i64, ['i64->ptr', stp], 8, dl],
                [
                    'let-mv',
                    [[pre, i64], [pst, i64]],
                    [call, "rt_acr_upb_splice_pre", th, fd, sh, sfd, cnt, stp],
                    ['if', ['!=', pst, 0], [ret, ['if', ['==', pst, 1], pre, -1]]],
                    [store, i64, ['i64->ptr', stp], 16, pre],
                    [ret, [call, "rt_acr_upb_splice_pipe", th, fd, sh, sfd, cnt, stp]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_splice_pipe",
            [[th, i64], [fd, i64], [sh, i64], [sfd, i64], [cnt, i64], [stp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [pfds, i64, ['ptr->i64', [alloca, 8]]],
                    [tmo_ms, i64, [load, i64, ['i64->ptr', stp], 0]],
                    [deadline, i64, [load, i64, ['i64->ptr', stp], 8]],
                    [act, i64, [call, "rt_acr_current_actor"]],
                    [prc, i64, [sys, pipe2, pfds, 526336]]
                ],
                ['if', ['<', prc, 0], [ret, -1]],
                [
                    'let',
                    [
                        [pr, i64, [zext, i64, [load, i32, ['i64->ptr', pfds], 0]]],
                        [pw, i64, [zext, i64, [load, i32, ['i64->ptr', pfds], 4]]],
                        [tot, i64, [load, i64, ['i64->ptr', stp], 16]],
                        [inpipe, i64, 0],
                        [eof, i64, 0],
                        [ok, i64, 1]
                    ],
                    [
                        while,
                        ['!=', ok, 0],
                        ['if', ['==', [call, "rt_acr_xfer_live", act, deadline], 0], [progn, ['set!', ok, 0], [break]]],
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
                                ['set!', tot, ['+', tot, rc]]
                            ]
                        ]
                    ],
                    ['sys-void', close, pr],
                    ['sys-void', close, pw],
                    [ret, ['if', ['!=', ok, 0], tot, -1]]
                ]
            ]
        ]
    ].

%% Return the SEND routines: staged chunk loop, the write hook and the synchronous tail
%% that finishes a write whose ring retired mid-transfer without resending any byte.
% local
xa_acr_upb_send_routines() ->
    [
        [
            routine,
            "rt_acr_upb_send_loop",
            [[sb, i64], [th, i64], [fd, i64], [data, val], [tmo_ms, i64], [stg, i64], [off0, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [slen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', data], 2]], 8]],
                    [cap, i64, ['if', ['>', ['-', slen, off0], 4096], 65536, 4096]],
                    [w, i64, ['ptr->i64', [alloca, 208]]],
                    [lk, i64, sb],
                    [off, i64, off0],
                    [deadline, i64, -1],
                    [first, i64, 1]
                ],
                [
                    while,
                    ['<', off, slen],
                    [
                        'let',
                        [[chunk, i64, ['if', ['>', ['-', slen, off], cap], cap, ['-', slen, off]]], [sent, i64, 0]],
                        [
                            'if',
                            ['!=', off, off0],
                            [
                                memcpy,
                                ['i64->ptr', stg],
                                ['i64->ptr', ['+', ['+', ['-', ['val->i64', data], 2], 16], off]],
                                chunk
                            ]
                        ],
                        [
                            while,
                            ['<', sent, chunk],
                            [
                                'let',
                                [[rel, i64, 0], [dl, i64, 0]],
                                [
                                    'if',
                                    ['>', tmo_ms, 0],
                                    [
                                        'if',
                                        ['!=', first, 0],
                                        ['set!', rel, ['*', ['if', ['>', tmo_ms, 86400000], 86400000, tmo_ms], 1000000]],
                                        [
                                            'let-mv',
                                            [[d2, i64], [w2, i64]],
                                            [call, "rt_acr_net_wait_dl", deadline, tmo_ms],
                                            ['set!', deadline, d2],
                                            ['set!', dl, w2]
                                        ]
                                    ]
                                ],
                                ['set!', first, 0],
                                ['if', ['<', dl, 0], [ret, ['+', off, sent], 1]],
                                [
                                    'if',
                                    ['==', lk, 0],
                                    [
                                        'let',
                                        [[b, i64, [call, "rt_acr_upb_begin", fd]]],
                                        [
                                            'if',
                                            ['==', ['and', b, 1], 0],
                                            [progn, ['if', ['!=', b, 0], ['call-void', "rt_spin_unlock", b]], [ret, ['+', off, sent], 2]]
                                        ],
                                        ['set!', lk, ['and', b, -2]]
                                    ]
                                ],
                                ['call-void', "rt_acr_upb_fill", w, fd, th, 26, rel, dl],
                                [store, i64, ['i64->ptr', w], 184, ['+', stg, sent]],
                                [store, i64, ['i64->ptr', w], 192, ['-', chunk, sent]],
                                [
                                    'let',
                                    [[rc, i64, [call, "rt_acr_upb_park", lk, w]]],
                                    ['set!', lk, 0],
                                    [
                                        'if',
                                        ['and', ['!=', rel, 0], ['==', [load, i64, ['i64->ptr', w], 144], 0]],
                                        ['set!', deadline, [load, i64, ['i64->ptr', w], 32]]
                                    ],
                                    ['if', ['==', rc, -1000], [ret, ['+', off, sent], 2]],
                                    ['if', ['<=', rc, 0], [ret, ['+', off, sent], 1]],
                                    ['set!', sent, ['+', sent, rc]]
                                ]
                            ]
                        ],
                        ['set!', off, ['+', off, chunk]]
                    ]
                ],
                [ret, off, 0]
            ]
        ],
        [
            routine,
            "rt_acr_upb_send_sync",
            [[th, i64], [fd, i64], [data, val], [off0, i64], [tmo_ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [slen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', data], 2]], 8]],
                    [off, i64, off0],
                    [deadline, i64, -1]
                ],
                [
                    while,
                    ['<', off, slen],
                    [
                        'let*',
                        [
                            [p, i64, ['+', ['+', ['-', ['val->i64', data], 2], 16], off]],
                            [rc, i64, [sys, sendto, fd, p, ['-', slen, off], 16448, 0, 0]]
                        ],
                        ['if', ['==', rc, -4], [continue]],
                        [
                            'if',
                            ['==', rc, -11],
                            [
                                'let',
                                [[wdl, i64, -1]],
                                ['if', ['==', tmo_ms, 0], [ret, -1]],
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
                                ['if', ['and', ['>', tmo_ms, 0], ['<', wdl, 0]], [ret, -1]],
                                ['if', ['<=', [call, "rt_acr_reactor_wait_fd_dl", fd, 4, wdl, ['+', th, 1]], 0], [ret, -1]],
                                [continue]
                            ]
                        ],
                        ['if', ['<=', rc, 0], [ret, -1]],
                        ['set!', off, ['+', off, rc]]
                    ]
                ],
                [ret, off]
            ]
        ],
        [
            routine,
            "rt_acr_upb_write_sync",
            [[th, i64], [fd, i64], [data, val], [off0, i64], [tmo_ms, i64]],
            '->',
            [val],
            ['if', ['==', off0, 0], [ret, ['fix-word', -8]]],
            [
                'let',
                [[total, i64, [call, "rt_acr_upb_send_sync", th, fd, data, off0, tmo_ms]]],
                ['call-void', "rt_acr_tcp_fd_put", th],
                [ret, ['if', ['>=', total, 0], ['fix-word', [shl, total, 3]], [nil]]]
            ]
        ],
        [
            routine,
            "rt_acr_upb_write_ops",
            [[th, i64], [fd, i64], [data, val], [tmo_ms, i64], [off0, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [slen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', data], 2]], 8]],
                    [big, i64, ['if', ['>', ['-', slen, off0], 4096], 1, 0]],
                    [sbuf, i64, ['ptr->i64', [alloca, 4096]]],
                    [
                        tslot,
                        i64,
                        [
                            '+',
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                            [shl, ['and', th, 4095], 6]
                        ]
                    ],
                    [stg, i64, ['if', ['!=', big, 0], [sys, mmap, 0, 65536, 3, 34, -1, 0], sbuf]]
                ],
                [
                    'if',
                    ['or', ['<=', stg, 0], ['u>', stg, -4096]],
                    [tailcall, "rt_acr_upb_write_sync", th, fd, data, off0, tmo_ms]
                ],
                [
                    'let',
                    [
                        [
                            chunk,
                            i64,
                            [
                                'if',
                                ['>', ['-', slen, off0], ['if', ['!=', big, 0], 65536, 4096]],
                                ['if', ['!=', big, 0], 65536, 4096],
                                ['-', slen, off0]
                            ]
                        ]
                    ],
                    [
                        memcpy,
                        ['i64->ptr', stg],
                        ['i64->ptr', ['+', ['+', ['-', ['val->i64', data], 2], 16], off0]],
                        chunk
                    ]
                ],
                [
                    'let',
                    [[sbl, i64, [call, "rt_acr_upb_begin", fd]]],
                    [
                        'if',
                        ['==', ['and', sbl, 1], 0],
                        [
                            progn,
                            ['if', ['!=', sbl, 0], ['call-void', "rt_spin_unlock", sbl]],
                            ['if', ['!=', big, 0], ['sys-void', munmap, stg, 65536]],
                            [tailcall, "rt_acr_upb_write_sync", th, fd, data, off0, tmo_ms]
                        ]
                    ],
                    [xadd, i64, ['i64->ptr', tslot], 40, 1],
                    [
                        'let-mv',
                        [[off, i64], [status, i64]],
                        [call, "rt_acr_upb_send_loop", ['and', sbl, -2], th, fd, data, tmo_ms, stg, off0],
                        [xadd, i64, ['i64->ptr', tslot], 40, -1],
                        ['if', ['!=', big, 0], ['sys-void', munmap, stg, 65536]],
                        [
                            'let',
                            [
                                [
                                    total,
                                    i64,
                                    [
                                        'if',
                                        ['==', status, 0],
                                        off,
                                        ['if', ['==', status, 2], [call, "rt_acr_upb_send_sync", th, fd, data, off, tmo_ms], -1]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_acr_tcp_fd_put", th],
                            [ret, ['if', ['>=', total, 0], ['fix-word', [shl, total, 3]], [nil]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_alone_p",
            nil,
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
                            ['==', ['load-acq', i64, ['i64->ptr', cw], 152], 0],
                            ['==', ['load-acq', i64, ['i64->ptr', cw], 80], 0]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_write",
            [[th, i64], [fd, i64], [data, val], [tmo_ms, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [on, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_pbuf_on"]], 0]],
                    [slen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', data], 2]], 8]],
                    [
                        tslot,
                        i64,
                        [
                            '+',
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                            [shl, ['and', th, 4095], 6]
                        ]
                    ]
                ],
                [
                    'if',
                    [
                        'or',
                        ['==', on, 0],
                        ['==', tmo_ms, 0],
                        ['==', slen, 0],
                        ['>', slen, 1048576],
                        ['!=', [load, i64, ['i64->ptr', tslot], 24], 1]
                    ],
                    [ret, ['fix-word', -8]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['>', slen, 65536],
                        ['!=', ['and', on, 65536], 0],
                        ['!=', ['load-acq', i64, ['i64->ptr', tslot], 40], 0],
                        ['==', [call, "rt_acr_upb_alone_p"], 0]
                    ],
                    [tailcall, "rt_acr_upb_write_ops", th, fd, data, tmo_ms, 0]
                ],
                [
                    'let',
                    [[rc, i64, [sys, sendto, fd, ['+', ['-', ['val->i64', data], 2], 16], slen, 16448, 0, 0]]],
                    [
                        'if',
                        ['or', ['==', rc, -11], ['==', rc, -4]],
                        [tailcall, "rt_acr_upb_write_ops", th, fd, data, tmo_ms, 0]
                    ],
                    [
                        'if',
                        ['and', ['>', rc, 0], ['<', rc, slen]],
                        [tailcall, "rt_acr_upb_write_ops", th, fd, data, tmo_ms, rc]
                    ],
                    ['call-void', "rt_acr_tcp_fd_put", th],
                    [ret, ['if', ['>', rc, 0], ['fix-word', [shl, rc, 3]], [nil]]]
                ]
            ]
        ]
    ].

%% Return every completion I/O Alien-S v2 form, appended to the reactor's form list.
xa_acr_upb_routines() ->
    xa_append_fast(
        xa_acr_upb_data_forms(),
        xa_append_fast(
            xa_acr_upb_ring_routines(),
            xa_append_fast(
                xa_acr_upb_stash_routines(),
                xa_append_fast(
                    xa_acr_upb_cqe_routines(),
                    xa_append_fast(
                        xa_acr_upb_cancel_routines(),
                        xa_append_fast(
                            xa_acr_upb_op_routines(),
                            xa_append_fast(
                                xa_acr_upb_read_routines(),
                                xa_append_fast(
                                    xa_acr_upb_spill_routines(),
                                    xa_append_fast(xa_acr_upb_splice_routines(), xa_acr_upb_send_routines())
                                )
                            )
                        )
                    )
                )
            )
        )
    ).

%% Return the exact signature allowlist for every routine in xa-acr-upb-routines.
xa_acr_upb_expected_sigs() ->
    [
        ["rt_acr_upb_choose", nil, ["i64"]],
        ["rt_acr_upb_setup", ["i64"], ["i64"]],
        ["rt_acr_uring_dispose", ["i64"], nil],
        ["rt_acr_upb_recycle_locked", ["i64", "i64"], nil],
        ["rt_acr_upb_ent", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_pinned", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_sqe_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_put_sqe", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_push_locked", ["i64", "i64", "i64", "i64"], nil],
        ["rt_acr_upb_take_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_forget_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_ms_cqe_locked", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_deliver_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_find_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_cqe_locked", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_cancel_locked", ["i64", "i64", "i64"], nil],
        ["rt_acr_upb_retire_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_test_stat", ["i64"], ["i64"]],
        ["rt_acr_upb_begin", ["i64"], ["i64"]],
        ["rt_acr_upb_park", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_token_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_stream_p", ["i64"], ["i64"]],
        ["rt_acr_upb_fill", ["i64", "i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_upb_unlock_wake", ["i64", "i64"], nil],
        ["rt_acr_upb_recv_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_ring_read", ["i64", "i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_read_result", ["i64", "i64", "i64"], ["val"]],
        ["rt_acr_upb_read", ["i64", "i64", "i64", "i64"], ["val"]],
        ["rt_acr_upb_spill_all_locked", ["i64"], nil],
        ["rt_acr_upb_spill_put_locked", ["i64", "i64", "i64", "i64"], nil],
        ["rt_acr_upb_spill_take", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_spill_drop", ["i64"], nil],
        ["rt_acr_upb_relay", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_detach_read", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_splice_pre", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_tcp_splice_impl", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_splice_pipe", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_send_loop", ["i64", "i64", "i64", "val", "i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_upb_send_sync", ["i64", "i64", "val", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_write_sync", ["i64", "i64", "val", "i64", "i64"], ["val"]],
        ["rt_acr_upb_write_ops", ["i64", "i64", "val", "i64", "i64"], ["val"]],
        ["rt_acr_upb_alone_p", nil, ["i64"]],
        ["rt_acr_upb_write", ["i64", "i64", "val", "i64"], ["val"]]
    ].

%% Return the trailing uring-only .data IR: the issuer-rejection counter and the requested
%% buffer count. Emitters place it after all other data so no epoll offset moves.
xa_acr_upb_uring_data_ir() ->
    lists:reverse(xa_asm(nil, label("acr_uring_eexist"), quad_data(0), label("acr_uring_pbuf_on"), quad_data(0))).

