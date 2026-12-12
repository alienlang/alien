% [Alien pure view (erlang) | 27 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_upb_routines/0, xa_acr_upb_expected_sigs/0, xa_acr_upb_uring_data_ir/0]).

%% Return the environment key read once when the DEFER ring mode is chosen.
% local
xa_acr_upb_data_forms() ->
    [
        [data, "acr_d_env_uring_pbuf", "raw", "ALIEN_ACR_URING_PBUF="],
        [data, "acr_d_env_uring_send_all", "raw", "ALIEN_ACR_URING_SEND_ALL="],
        [data, "acr_d_env_uring_accept", "raw", "ALIEN_ACR_URING_ACCEPT="],
        [data, "acr_d_env_uring_batch", "raw", "ALIEN_ACR_URING_BATCH="],
        [data, "acr_d_env_uring_send_pool_cap", "raw", "ALIEN_ACR_URING_SEND_POOL_CAP="],
        [data, "acr_d_env_uring_udp_mshot", "raw", "ALIEN_ACR_URING_UDP_MSHOT="],
        [data, "acr_d_env_uring_send_zc", "raw", "ALIEN_ACR_URING_SEND_ZC="]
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
                [
                    'let',
                    [
                        [
                            batch,
                            i64,
                            [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring_batch"]], 22, 0, 0, 1]
                        ],
                        [
                            accept,
                            i64,
                            [
                                'if',
                                [
                                    '!=',
                                    [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring_accept"]], 23, 1, 0, 1],
                                    0
                                ],
                                [call, "rt_acr_upb_accept_probe"],
                                0
                            ]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_uring_batch_on"]], 0, batch],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_uring_accept_ok"]], 0, accept]
                ],
                [
                    'let',
                    [
                        [
                            pc,
                            i64,
                            [
                                call,
                                "rt_acr_parse_env_u64",
                                ['val->i64', [data, "acr_d_env_uring_send_pool_cap"]],
                                30,
                                4194304,
                                0,
                                8388608
                            ]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_upb_stg_cap"]], 0, ['+', [shr, pc, 16], 1]]
                ],
                [
                    'let',
                    [[p3, i64, [call, "rt_acr_p3_probe"]]],
                    [
                        'store-rel',
                        i64,
                        ['i64->ptr', ['sym-addr', "acr_uring_p3_ok"]],
                        0,
                        ['and', p3, ['if', ['<', v, 2], 2, 6]]
                    ]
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
                    [store, i64, ['i64->ptr', r], 4208, 0],
                    [store, i64, ['i64->ptr', r], 4216, 0],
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
                [
                    'let',
                    [[m, i64, [load, i64, ['i64->ptr', r], 4096]]],
                    ['if', ['!=', m, 0], ['sys-void', munmap, m, 524288]]
                ],
                ['call-void', "rt_acr_udp_ring_dispose", r],
                ['call-void', "rt_acr_zc_abandon", r],
                ['call-void', "rt_acr_p3_stat_retire", r],
                ['call-void', "rt_acr_upb_stg_drain"],
                ['sys-void', munmap, r, 8192]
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
                ['if', ['==', r, 0], [ret, 0]],
                ['if', ['!=', [call, "rt_acr_upb_accept_state", r, fd], 0], [ret, 1]],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', r], 4064], 0],
                    [
                        'let',
                        [[e, i64, [call, "rt_acr_upb_ent", r, fd]]],
                        [
                            'if',
                            [
                                '!=',
                                [
                                    'or',
                                    ['or', [load, i64, ['i64->ptr', e], 0], [load, i64, ['i64->ptr', e], 8]],
                                    [load, i64, ['i64->ptr', e], 24]
                                ],
                                0
                            ],
                            [ret, 1]
                        ]
                    ]
                ],
                [
                    'let',
                    [[idx, i64, [load, i64, ['i64->ptr', r], 4272]]],
                    [
                        ret,
                        [
                            'if',
                            ['and', ['!=', idx, 0], ['!=', [load, i64, ['i64->ptr', ['+', idx, [shl, fd, 3]]], 0], 0]],
                            1,
                            0
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Emit the private live ACCEPT probe; no listener state is installed on its test ring.
% local
xa_acr_upb_accept_probe_routines() ->
    [
        [
            routine,
            "rt_acr_upb_accept_probe",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [apple, [ret, 0]],
                [android, [ret, 0]],
                [
                    portable,
                    [
                        'let',
                        [[r, i64, [call, "rt_acr_uring_open", 1, 12800]], [ok, i64, 0]],
                        ['if', ['==', r, 0], [ret, 0]],
                        [
                            'if',
                            ['!=', [call, "rt_acr_uring_enable_locked", r], 0],
                            [
                                'let',
                                [[lfd, i64, [sys, socket, 2, 526337, 0]]],
                                [
                                    'if',
                                    ['>=', lfd, 0],
                                    [
                                        progn,
                                        ['set!', ok, [call, "rt_acr_upb_accept_probe_connect", r, lfd]],
                                        ['call-void', "rt_acr_uring_dispose", r],
                                        ['sys-void', close, lfd],
                                        [ret, ok]
                                    ]
                                ]
                            ]
                        ],
                        ['call-void', "rt_acr_uring_dispose", r],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_probe_connect",
            [[r, i64], [lfd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[sa, i64, ['ptr->i64', [alloca, 16]]], [alen, i64, ['ptr->i64', [alloca, 8]]], [ok, i64, 0]],
                [store, i64, ['i64->ptr', sa], 0, ['or', 2, [shl, 16777343, 32]]],
                [store, i64, ['i64->ptr', sa], 8, 0],
                [store, i32, ['i64->ptr', alen], 0, [trunc, i32, 16]],
                [
                    'if',
                    [
                        'or',
                        ['<', [sys, bind, lfd, sa, 16], 0],
                        ['<', [sys, listen, lfd, 1], 0],
                        ['<', [call, "rt_acr_sys_getsockname", lfd, sa, alen], 0]
                    ],
                    [ret, 0]
                ],
                [
                    'let',
                    [[fd, i64, [sys, socket, 2, 526337, 0]]],
                    ['if', ['<', fd, 0], [ret, 0]],
                    [
                        'let',
                        [[rc, i64, [sys, connect, fd, sa, 16]]],
                        [
                            'if',
                            [
                                'and',
                                ['or', ['==', rc, 0], ['==', rc, -115]],
                                ['!=', [call, "rt_acr_uring_put_locked", r, 13, lfd, 1, 1], 0]
                            ],
                            [
                                progn,
                                ['call-void', "rt_acr_uring_submit_wait", r, 1, 100000000],
                                [
                                    'if',
                                    ['!=', [call, "rt_acr_uring_put_locked", r, 14, -1, 1, -2], 0],
                                    ['call-void', "rt_acr_uring_submit_wait", r, [call, "rt_acr_uring_pending", r], 0]
                                ],
                                ['set!', ok, [call, "rt_acr_upb_accept_probe_drain", r]]
                            ]
                        ]
                    ],
                    ['sys-void', close, fd]
                ],
                [ret, ok]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_probe_drain",
            [[r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [head, i64, [load, i64, ['i64->ptr', r], 96]],
                    [tail, i64, [load, i64, ['i64->ptr', r], 104]],
                    [cq, i64, [load, i64, ['i64->ptr', r], 112]],
                    [mask, i64, [load, i64, ['i64->ptr', r], 120]],
                    [ok, i64, 0]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [
                            [h, i64, [zext, i64, [load, i32, ['i64->ptr', head], 0]]],
                            ['end', i64, [zext, i64, ['load-acq', i32, ['i64->ptr', tail], 0]]]
                        ],
                        [
                            while,
                            ['!=', h, 'end'],
                            [
                                'let*',
                                [
                                    [c, ptr, ['i64->ptr', ['+', cq, [shl, ['and', h, mask], 4]]]],
                                    [fd, i64, [sext, i64, [load, i32, c, 8]]]
                                ],
                                [
                                    'if',
                                    ['and', ['==', [load, i64, c, 0], 1], ['>=', fd, 0]],
                                    [
                                        progn,
                                        ['if', ['!=', ['and', [zext, i64, [load, i32, c, 12]], 2], 0], ['set!', ok, 1]],
                                        ['sys-void', close, fd]
                                    ]
                                ]
                            ],
                            ['set!', h, ['and', ['+', h, 1], 4294967295]]
                        ],
                        ['store-rel', i32, ['i64->ptr', head], 0, [trunc, i32, h]]
                    ],
                    ['if', ['==', [call, "rt_acr_uring_needs_enter", r], 0], [ret, ok]],
                    [
                        'let',
                        [[rc, i64, [call, "rt_acr_uring_enter", r, 0, 0, 1, 0, 0]]],
                        ['if', ['and', ['<', rc, 0], ['!=', rc, -4], ['!=', rc, -16], ['!=', rc, -11]], [ret, 0]]
                    ]
                ],
                [ret, ok]
            ]
        ]
    ].

%% Emit the listener table protected by each home shard's lock.
% local
xa_acr_upb_accept_table_routines() ->
    [
        [
            routine,
            "rt_acr_upb_accept_state",
            [[r, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[m, i64, [load, i64, ['i64->ptr', r], 4096]]],
                [
                    ret,
                    [
                        'if',
                        ['or', ['==', m, 0], ['u>=', fd, 65535]],
                        0,
                        [load, i64, ['i64->ptr', ['+', m, [shl, fd, 3]]], 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_new_locked",
            [[r, i64], [fd, i64], [h, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['let', [[old, i64, [call, "rt_acr_upb_accept_state", r, fd]]], ['if', ['!=', old, 0], [ret, old]]],
            [
                'let',
                [[m, i64, [load, i64, ['i64->ptr', r], 4096]]],
                [
                    'if',
                    ['==', m, 0],
                    [
                        progn,
                        ['set!', m, [sys, mmap, 0, 524288, 3, 34, -1, 0]],
                        [
                            'if',
                            ['or', ['<=', m, 0], ['u>', m, -4096]],
                            [progn, [store, i64, ['i64->ptr', r], 4192, ['+', [load, i64, ['i64->ptr', r], 4192], 1]], [ret, 0]]
                        ],
                        [store, i64, ['i64->ptr', r], 4096, m]
                    ]
                ],
                [
                    'let',
                    [[a, i64, [sys, mmap, 0, 266240, 3, 34, -1, 0]], [head, i64, [load, i64, ['i64->ptr', r], 4104]]],
                    [
                        'if',
                        ['or', ['<=', a, 0], ['u>', a, -4096]],
                        [progn, [store, i64, ['i64->ptr', r], 4192, ['+', [load, i64, ['i64->ptr', r], 4192], 1]], [ret, 0]]
                    ],
                    [store, i64, ['i64->ptr', a], 0, head],
                    ['if', ['!=', head, 0], [store, i64, ['i64->ptr', head], 8, a]],
                    [store, i64, ['i64->ptr', a], 16, fd],
                    [store, i64, ['i64->ptr', a], 56, h],
                    [store, i64, ['i64->ptr', r], 4104, a],
                    [store, i64, ['i64->ptr', ['+', m, [shl, fd, 3]]], 0, a],
                    [ret, a]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_pop_locked",
            [[r, i64], [a, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[head, i64, [load, i64, ['i64->ptr', a], 40]], ['end', i64, [load, i64, ['i64->ptr', a], 48]]],
                ['if', ['==', head, 'end'], [ret, -1]],
                [
                    'if',
                    ['==', ['+', head, 1], 'end'],
                    [progn, [store, i64, ['i64->ptr', a], 40, 0], [store, i64, ['i64->ptr', a], 48, 0]],
                    [store, i64, ['i64->ptr', a], 40, ['+', head, 1]]
                ],
                [
                    'if',
                    ['!=', r, 0],
                    [store, i64, ['i64->ptr', r], 4176, ['-', [load, i64, ['i64->ptr', r], 4176], 1]]
                ],
                [ret, [zext, i64, [load, i32, ['i64->ptr', ['+', a, [shl, ['and', head, 65535], 2]]], 64]]]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_push_locked",
            [[r, i64], [a, i64], [fd, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[head, i64, [load, i64, ['i64->ptr', a], 40]], [tail, i64, [load, i64, ['i64->ptr', a], 48]]],
                ['if', ['>=', ['-', tail, head], 65536], [progn, ['sys-void', close, fd], [ret]]],
                [store, i32, ['i64->ptr', ['+', a, [shl, ['and', tail, 65535], 2]]], 64, [trunc, i32, fd]],
                [store, i64, ['i64->ptr', a], 48, ['+', tail, 1]],
                [
                    'if',
                    ['!=', r, 0],
                    [store, i64, ['i64->ptr', r], 4176, ['+', [load, i64, ['i64->ptr', r], 4176], 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_detach_locked",
            [[r, i64], [a, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [next, i64, [load, i64, ['i64->ptr', a], 0]],
                    [prev, i64, [load, i64, ['i64->ptr', a], 8]],
                    [fd, i64, [load, i64, ['i64->ptr', a], 16]]
                ],
                [
                    'if',
                    ['==', prev, 0],
                    [store, i64, ['i64->ptr', r], 4104, next],
                    [store, i64, ['i64->ptr', prev], 0, next]
                ],
                ['if', ['!=', next, 0], [store, i64, ['i64->ptr', next], 8, prev]],
                [store, i64, ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 4096], [shl, fd, 3]]], 0, 0]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_clear_locked",
            [[r, i64], [a, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                while,
                ['==', 1, 1],
                [
                    'let',
                    [[cfd, i64, [call, "rt_acr_upb_accept_pop_locked", r, a]]],
                    ['if', ['<', cfd, 0], [ret]],
                    ['sys-void', close, cfd]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_drop_locked",
            [[sb, i64], [r, i64], [a, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_acr_upb_accept_detach_locked", r, a],
            ['call-void', "rt_acr_upb_accept_clear_locked", r, a],
            [
                'if',
                ['==', ['and', [load, i64, ['i64->ptr', a], 32], 8], 0],
                ['sys-void', munmap, a, 266240],
                [
                    progn,
                    [store, i64, ['i64->ptr', a], 0, [load, i64, ['i64->ptr', sb], 56]],
                    ['store-rel', i64, ['i64->ptr', sb], 56, a]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_release",
            [[sb, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                [
                    'or',
                    ['==', [load, i64, ['i64->ptr', sb], 64], 0],
                    ['==', ['load-acq', i64, ['i64->ptr', sb], 56], 0]
                ],
                [ret]
            ],
            ['call-void', "rt_spin_lock", sb],
            [
                'let',
                [[a, i64, [load, i64, ['i64->ptr', sb], 56]]],
                ['store-rel', i64, ['i64->ptr', sb], 56, 0],
                ['call-void', "rt_spin_unlock", sb],
                [
                    while,
                    ['!=', a, 0],
                    [
                        'let',
                        [[next, i64, [load, i64, ['i64->ptr', a], 0]], [h, i64, [load, i64, ['i64->ptr', a], 56]]],
                        ['sys-void', munmap, a, 266240],
                        ['call-void', "rt_acr_tcp_fd_put", h],
                        ['set!', a, next]
                    ]
                ]
            ]
        ]
    ].

%% Emit listener token publication and CQE delivery. A waiter owns a raw fd only after unlinking.
% local
xa_acr_upb_accept_cqe_routines() ->
    [
        [
            routine,
            "rt_acr_upb_accept_arm_locked",
            [[sb, i64], [r, i64], [a, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', [load, i64, ['i64->ptr', a], 24], 0], [ret, 1]],
            ['if', ['!=', ['and', [load, i64, ['i64->ptr', a], 32], 2], 0], [ret, 0]],
            [
                'let',
                [[id, i64, ['or', 65536, [call, "rt_acr_upb_token_locked", r, [load, i64, ['i64->ptr', a], 16], 0]]]],
                [
                    'if',
                    ['or', ['==', id, 65536], ['==', [call, "rt_acr_uring_enqueue_locked", r, id, 0], 0]],
                    [ret, 0]
                ],
                [store, i64, ['i64->ptr', a], 24, id],
                ['if', ['==', [call, "rt_acr_uring_local_p", sb], 0], ['call-void', "rt_acr_uring_kick", sb]],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_sqe_locked",
            [[r, i64], [id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[fd, i64, ['-', ['and', id, 131071], 65537]], [a, i64, [call, "rt_acr_upb_accept_state", r, fd]]],
                [
                    'if',
                    [
                        'or',
                        ['==', a, 0],
                        ['!=', [load, i64, ['i64->ptr', a], 24], id],
                        ['!=', ['and', [load, i64, ['i64->ptr', a], 32], 2], 0]
                    ],
                    [ret, 1]
                ],
                [
                    'let',
                    [[mode, i64, [load, i64, ['i64->ptr', r], 4232]], [f, i64, [load, i64, ['i64->ptr', a], 32]]],
                    [
                        'if',
                        ['==', [call, "rt_acr_uring_put_locked", r, 13, fd, ['if', ['==', mode, 0], 1, 0], id], 0],
                        [ret, 0]
                    ],
                    ['if', ['!=', mode, 0], [store, i64, ['i64->ptr', r], 4232, 0]],
                    [
                        'if',
                        ['!=', ['and', f, 4], 0],
                        [store, i64, ['i64->ptr', r], 4144, ['+', [load, i64, ['i64->ptr', r], 4144], 1]]
                    ],
                    [store, i64, ['i64->ptr', a], 32, ['or', f, ['if', ['==', mode, 2], 69, 5]]]
                ],
                [store, i64, ['i64->ptr', r], 4120, ['+', [load, i64, ['i64->ptr', r], 4120], 1]],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_disarm_locked",
            [[sb, i64], [r, i64], [a, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[id, i64, [load, i64, ['i64->ptr', a], 24]], [f, i64, [load, i64, ['i64->ptr', a], 32]]],
                ['if', ['or', ['==', id, 0], ['!=', ['and', f, 18], 0]], [ret]],
                ['if', ['==', ['and', f, 1], 0], [progn, [store, i64, ['i64->ptr', a], 24, 0], [ret]]],
                [
                    'if',
                    ['!=', [call, "rt_acr_uring_cancel_token_locked", r, id], 0],
                    [
                        progn,
                        [store, i64, ['i64->ptr', a], 32, ['or', f, 16]],
                        [store, i64, ['i64->ptr', r], 4152, ['+', [load, i64, ['i64->ptr', r], 4152], 1]],
                        ['if', ['==', [call, "rt_acr_uring_local_p", sb], 0], ['call-void', "rt_acr_uring_kick", sb]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_has_waiter",
            [[fd, i64], [backend, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, [load, i64, ['i64->ptr', [call, "rt_acr_reactor_fdwt_ptr", fd]], 0]]],
                [
                    while,
                    ['!=', w, 0],
                    ['if', ['==', [load, i64, ['i64->ptr', w], 112], backend], [ret, 1]],
                    ['set!', w, [load, i64, ['i64->ptr', w], 120]]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_upb_accept_idle_locked",
            [[sb, i64], [r, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', [load, i64, ['i64->ptr', r], 4200], 0], [ret]],
            ['store-rel', i64, ['i64->ptr', r], 4200, 0],
            [
                'let',
                [[a, i64, [load, i64, ['i64->ptr', r], 4104]]],
                [
                    while,
                    ['!=', a, 0],
                    [
                        'if',
                        [
                            'and',
                            ['!=', [load, i64, ['i64->ptr', a], 24], 0],
                            ['==', [call, "rt_acr_upb_accept_has_waiter", [load, i64, ['i64->ptr', a], 16], 6], 0]
                        ],
                        ['call-void', "rt_acr_upb_accept_disarm_locked", sb, r, a]
                    ],
                    ['set!', a, [load, i64, ['i64->ptr', a], 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_deliver_locked",
            [[sb, i64], [fd, i64], [res, i64], [all, i64], [wake0, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [[wake, i64, wake0]],
                [
                    'let-mv',
                    [[c0, i64], [off, i64]],
                    [call, "rt_acr_reactor_fd_iter", ['+', sb, 24], fd],
                    [
                        'let',
                        [[w, i64, c0]],
                        [
                            while,
                            ['!=', w, 0],
                            [
                                'let',
                                [[next, i64, [load, i64, ['i64->ptr', ['+', w, off]], 0]]],
                                [
                                    'if',
                                    ['and', ['==', [load, i64, ['i64->ptr', w], 16], fd], ['==', [load, i64, ['i64->ptr', w], 112], 6]],
                                    [
                                        progn,
                                        ['call-void', "rt_acr_reactor_unlink_locked", ['+', sb, 24], w],
                                        [store, i64, ['i64->ptr', w], 48, res],
                                        [store, i64, ['i64->ptr', w], 0, wake],
                                        ['set!', wake, w],
                                        ['if', ['==', all, 0], [ret, wake, 1]]
                                    ]
                                ],
                                ['set!', w, next]
                            ]
                        ]
                    ]
                ],
                [ret, wake, 0]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_offer_locked",
            [[sb, i64], [r, i64], [a, i64], [cfd, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[wake, i64], [taken, i64]],
                [
                    call,
                    "rt_acr_upb_accept_deliver_locked",
                    sb,
                    [load, i64, ['i64->ptr', a], 16],
                    ['+', cfd, 1],
                    0,
                    wake0
                ],
                [
                    'if',
                    ['==', taken, 0],
                    [
                        progn,
                        ['call-void', "rt_acr_upb_accept_push_locked", r, a, cfd],
                        [
                            'if',
                            ['>=', ['-', [load, i64, ['i64->ptr', a], 48], [load, i64, ['i64->ptr', a], 40]], 128],
                            ['call-void', "rt_acr_upb_accept_disarm_locked", sb, r, a]
                        ]
                    ]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_cqe_locked",
            [[sb, i64], [r, i64], [id, i64], [result, i64], [flags, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [fd, i64, ['-', ['and', id, 131071], 65537]],
                    [a, i64, [call, "rt_acr_upb_accept_state", r, fd]],
                    [terminal, i64, ['if', ['==', ['and', flags, 2], 0], 1, 0]],
                    [wake, i64, wake0]
                ],
                [
                    'if',
                    ['or', ['==', a, 0], ['!=', [load, i64, ['i64->ptr', a], 24], id]],
                    [progn, ['if', ['>=', result, 0], ['sys-void', close, result]], [ret, wake]]
                ],
                [
                    'let',
                    [[f, i64, [load, i64, ['i64->ptr', a], 32]], [res, i64, result]],
                    [
                        'if',
                        ['!=', terminal, 0],
                        [
                            progn,
                            [store, i64, ['i64->ptr', a], 24, 0],
                            [store, i64, ['i64->ptr', a], 32, ['and', f, -114]],
                            [
                                'if',
                                ['and', ['!=', ['and', f, 64], 0], ['>=', res, 0]],
                                [progn, ['sys-void', close, res], ['set!', res, -24]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['!=', ['and', f, 2], 0],
                            ['==', res, -9],
                            ['==', [call, "rt_acr_tcp_fd_live_p", [load, i64, ['i64->ptr', a], 56]], 0]
                        ],
                        [
                            progn,
                            ['if', ['>=', res, 0], ['sys-void', close, res]],
                            [
                                'let-mv',
                                [[w, i64], ['_taken', i64]],
                                [call, "rt_acr_upb_accept_deliver_locked", sb, fd, -9, 1, wake],
                                ['set!', wake, w]
                            ],
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', terminal, 0],
                                    ['!=', ['and', f, 8], 0],
                                    ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0]
                                ],
                                ['call-void', "rt_acr_upb_accept_drop_locked", sb, r, a]
                            ],
                            [ret, wake]
                        ]
                    ],
                    [
                        'if',
                        ['>=', res, 0],
                        [
                            progn,
                            [store, i64, ['i64->ptr', r], 4128, ['+', [load, i64, ['i64->ptr', r], 4128], 1]],
                            [
                                'if',
                                ['!=', terminal, 0],
                                [store, i64, ['i64->ptr', r], 4224, ['+', [load, i64, ['i64->ptr', r], 4224], 1]]
                            ],
                            [store, i64, ['i64->ptr', r], 272, 1],
                            [
                                'if',
                                ['u>=', res, 1048576],
                                ['sys-void', close, res],
                                ['set!', wake, [call, "rt_acr_upb_accept_offer_locked", sb, r, a, res, wake]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['!=', terminal, 0], ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0]],
                        [
                            'if',
                            ['or', ['>=', res, 0], ['==', res, -11], ['==', res, -103], ['==', res, -4], ['==', res, -125]],
                            [
                                'if',
                                [
                                    'or',
                                    ['!=', [call, "rt_acr_upb_accept_has_waiter", fd, 6], 0],
                                    [
                                        'and',
                                        ['!=', ['and', f, 32], 0],
                                        ['<', ['-', [load, i64, ['i64->ptr', a], 48], [load, i64, ['i64->ptr', a], 40]], 64]
                                    ]
                                ],
                                [call, "rt_acr_upb_accept_arm_locked", sb, r, a]
                            ],
                            [
                                'let-mv',
                                [[w, i64], ['_taken', i64]],
                                [call, "rt_acr_upb_accept_deliver_locked", sb, fd, res, 0, wake],
                                [
                                    'let-mv',
                                    [[retry, i64], ['_taken', i64]],
                                    [call, "rt_acr_upb_accept_deliver_locked", sb, fd, -1000, 1, w],
                                    ['set!', wake, retry]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_stat_locked",
            [[r, i64], [which, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [
                        off,
                        i64,
                        [
                            'if',
                            ['<', which, 32],
                            ['+', 4120, [shl, ['-', which, 27], 3]],
                            [
                                'if',
                                ['==', which, 32],
                                4176,
                                ['if', ['==', which, 33], 4192, ['+', 4160, [shl, ['-', which, 34], 3]]]
                            ]
                        ]
                    ]
                ],
                [
                    ret,
                    ['if', ['==', which, 38], [load, i64, ['i64->ptr', r], 4224], [load, i64, ['i64->ptr', r], off]]
                ]
            ]
        ]
    ].

%% Emit listener registration and the accept entry point, both using the handle's existing borrow.
% local
xa_acr_upb_accept_actor_routines() ->
    [
        [
            routine,
            "rt_acr_upb_accept_kind",
            [[h, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]]],
                [
                    ret,
                    ['if', ['==', [load, i64, ['i64->ptr', ['+', tbl, [shl, ['and', h, 1048575], 6]]], 24], 0], 1, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_ring_locked",
            [[sb, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', [load, i64, ['i64->ptr', sb], 64], 0], [ret, 0]],
            [
                'let',
                [[r, i64, [load, i64, ['i64->ptr', sb], 48]]],
                [
                    ret,
                    ['if', ['and', ['!=', r, 0], ['!=', ['and', [load, i64, ['i64->ptr', r], 240], 8192], 0]], r, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept",
            [[h, i64], [fd, i64], [tmo, i64], [dp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['u>=', fd, 65535], ['==', [call, "rt_acr_upb_accept_kind", h], 0]], [ret, -1000]],
            [
                'if',
                [
                    'and',
                    ['!=', tmo, 0],
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0],
                    ['!=', [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring"]], 19, 0, 0, 1], 0]
                ],
                ['call-void', "rt_acr_reactor_ensure"]
            ],
            [
                'if',
                [
                    'or',
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0],
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_accept_ok"]], 0], 0]
                ],
                [ret, -1000]
            ],
            [
                'let*',
                [
                    [tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]],
                    [slot, i64, ['+', tbl, [shl, ['and', h, 1048575], 6]]]
                ],
                [
                    while,
                    ['==', 1, 1],
                    ['if', ['!=', ['load-acq', i64, ['i64->ptr', slot], 32], 0], [ret, -1000]],
                    [
                        'let*',
                        [
                            [sb, i64, [call, "rt_acr_reactor_lock_route", fd, 1]],
                            [r, i64, [call, "rt_acr_upb_accept_ring_locked", sb]]
                        ],
                        [
                            'if',
                            ['==', [call, "rt_acr_tcp_fd_live_p", h], 0],
                            [progn, ['call-void', "rt_spin_unlock", sb], [ret, -9]]
                        ],
                        [
                            'if',
                            ['or', ['==', r, 0], ['!=', ['load-acq', i64, ['i64->ptr', slot], 32], 0]],
                            [progn, ['call-void', "rt_spin_unlock", sb], [ret, -1000]]
                        ],
                        [
                            'let',
                            [[rc, i64, [call, "rt_acr_upb_accept_wait_locked", sb, r, h, fd, tmo, dp]]],
                            ['if', ['!=', rc, -1001], [ret, rc]]
                        ]
                    ]
                ]
            ],
            [ret, -1000]
        ],
        [
            routine,
            "rt_acr_upb_accept_resume_locked",
            [[sb, i64], [r, i64], [a, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[f, i64, [load, i64, ['i64->ptr', a], 32]]],
                [
                    'if',
                    ['==', ['-', [load, i64, ['i64->ptr', a], 48], [load, i64, ['i64->ptr', a], 40]], 63],
                    [
                        progn,
                        [
                            'if',
                            ['!=', ['and', f, 16], 0],
                            [store, i64, ['i64->ptr', a], 32, ['or', f, 32]],
                            [call, "rt_acr_upb_accept_arm_locked", sb, r, a]
                        ],
                        ['store-rel', i64, ['i64->ptr', r], 4200, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_wait_locked",
            [[sb, i64], [r, i64], [h, i64], [fd, i64], [tmo, i64], [dp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [a, i64, [call, "rt_acr_upb_accept_state", r, fd]],
                    [act, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122888]], 0]],
                    [cfd, i64, -1]
                ],
                [
                    'if',
                    ['and', ['!=', act, 0], ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2]],
                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -4]]
                ],
                [
                    'if',
                    ['!=', a, 0],
                    [
                        progn,
                        ['set!', cfd, [call, "rt_acr_upb_accept_pop_locked", r, a]],
                        [
                            'if',
                            ['>=', cfd, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', r], 4136, ['+', [load, i64, ['i64->ptr', r], 4136], 1]],
                                ['call-void', "rt_acr_upb_accept_resume_locked", sb, r, a]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['<', cfd, 0],
                    [
                        progn,
                        ['set!', cfd, [sys, accept4, fd, 0, 0, 526336]],
                        [while, ['==', cfd, -4], ['set!', cfd, [sys, accept4, fd, 0, 0, 526336]]]
                    ]
                ],
                [
                    'if',
                    ['or', ['!=', cfd, -11], ['==', tmo, 0]],
                    [
                        progn,
                        ['call-void', "rt_spin_unlock", sb],
                        ['if', ['<', cfd, 0], [ret, cfd]],
                        [tailcall, "rt_acr_upb_accept_result", act, h, fd, ['+', cfd, 1]]
                    ]
                ],
                [
                    'if',
                    [
                        'and',
                        ['==', a, 0],
                        [
                            'or',
                            ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                            ['!=', [call, "rt_acr_upb_accept_has_waiter", fd, 0], 0],
                            ['!=', [call, "rt_acr_upb_accept_has_waiter", fd, 2], 0]
                        ]
                    ],
                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -1000]]
                ],
                ['if', ['==', a, 0], ['set!', a, [call, "rt_acr_upb_accept_new_locked", r, fd, h]]],
                [
                    'if',
                    [
                        'or',
                        ['==', a, 0],
                        [
                            'and',
                            ['==', [load, i64, ['i64->ptr', a], 24], 0],
                            ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0]
                        ]
                    ],
                    [progn, ['call-void', "rt_spin_unlock", sb], [ret, -1000]]
                ],
                [
                    'let',
                    [[w, i64, ['ptr->i64', [alloca, 208]]], [dl, i64, 0]],
                    [
                        'if',
                        ['>', tmo, 0],
                        [
                            'let-mv',
                            [[deadline, i64], ['end', i64]],
                            [call, "rt_acr_net_wait_dl", [load, i64, ['i64->ptr', dp], 0], tmo],
                            ['if', ['<', 'end', 0], [progn, ['call-void', "rt_spin_unlock", sb], [ret, -11]]],
                            [store, i64, ['i64->ptr', dp], 0, deadline],
                            ['set!', dl, 'end']
                        ]
                    ],
                    [
                        'if',
                        ['==', [call, "rt_acr_upb_accept_arm_locked", sb, r, a], 0],
                        [progn, ['call-void', "rt_spin_unlock", sb], [ret, -1000]]
                    ],
                    ['store-rel', i64, ['i64->ptr', r], 4200, 1],
                    ['call-void', "rt_acr_upb_fill", w, fd, h, 13, 0, dl],
                    [store, i64, ['i64->ptr', w], 112, 6],
                    [
                        'let',
                        [[rc, i64, [call, "rt_acr_upb_park", sb, w, 0]]],
                        ['if', ['==', rc, -1000], [ret, -1001]],
                        [tailcall, "rt_acr_upb_accept_result", act, h, fd, rc]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_result",
            [[act, i64], [h, i64], [lfd, i64], [rc, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<=', rc, 0], [ret, ['if', ['==', rc, 0], -11, rc]]],
            [
                'let',
                [[fd, i64, ['-', rc, 1]]],
                ['if', ['or', ['==', act, 0], ['!=', ['load-acq', i64, ['i64->ptr', act], 192], 2]], [ret, fd]],
                [
                    'let*',
                    [
                        [sb, i64, [call, "rt_acr_reactor_lock_home", lfd]],
                        [r, i64, [call, "rt_acr_upb_accept_ring_locked", sb]],
                        [a, i64, ['if', ['==', r, 0], 0, [call, "rt_acr_upb_accept_state", r, lfd]]],
                        [wake, i64, 0]
                    ],
                    [
                        'if',
                        ['and', ['u<', fd, 1048576], ['==', [call, "rt_acr_tcp_fd_live_p", h], 1]],
                        [
                            'if',
                            ['!=', [call, "rt_acr_upb_accept_saved", h, fd], -1],
                            ['set!', fd, -1],
                            [
                                progn,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', a, 0],
                                        ['!=', r, 0],
                                        ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                                        ['==', [call, "rt_acr_upb_accept_has_waiter", lfd, 0], 0],
                                        ['==', [call, "rt_acr_upb_accept_has_waiter", lfd, 2], 0]
                                    ],
                                    ['set!', a, [call, "rt_acr_upb_accept_new_locked", r, lfd, h]]
                                ],
                                [
                                    'if',
                                    ['!=', a, 0],
                                    [progn, ['set!', wake, [call, "rt_acr_upb_accept_offer_locked", sb, r, a, fd, 0]], ['set!', fd, -1]]
                                ]
                            ]
                        ]
                    ],
                    ['call-void', "rt_acr_upb_unlock_wake", sb, wake],
                    ['if', ['>=', fd, 0], ['sys-void', close, fd]]
                ],
                [ret, -4]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_saved",
            [[h, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]],
                    [ep, i64, ['+', tbl, [shl, ['and', h, 1048575], 6]]],
                    [out, i64, -1]
                ],
                ['if', ['==', ['load-acq', i64, ['i64->ptr', ep], 32], 0], [ret, -1]],
                [
                    'let',
                    [[lk, i64, [call, "rt_acr_tcp_fd_lock_ptr", h]]],
                    ['call-void', "rt_spin_lock", lk],
                    [
                        'let',
                        [[a, i64, [load, i64, ['i64->ptr', ep], 32]]],
                        [
                            'if',
                            [
                                'and',
                                ['!=', a, 0],
                                ['!=', [call, "rt_acr_tcp_fd_slot_locked", h], 0],
                                ['==', [load, i64, ['i64->ptr', ep], 24], 0]
                            ],
                            [
                                'if',
                                ['<', fd, 0],
                                [
                                    progn,
                                    ['set!', out, [call, "rt_acr_upb_accept_pop_locked", 0, a]],
                                    [
                                        'if',
                                        ['<', out, 0],
                                        [progn, ['store-rel', i64, ['i64->ptr', ep], 32, 0], ['sys-void', munmap, a, 266240]]
                                    ]
                                ],
                                [progn, ['call-void', "rt_acr_upb_accept_push_locked", 0, a, fd], ['set!', out, fd]]
                            ]
                        ]
                    ],
                    ['call-void', "rt_spin_unlock", lk]
                ],
                [ret, out]
            ]
        ]
    ].

%% Emit strict listener cancellation and retirement. Only terminal CQEs release active tokens.
% local
xa_acr_upb_accept_close_routines() ->
    [
        [
            routine,
            "rt_acr_upb_accept_close",
            [[h, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                [
                    'or',
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0],
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_accept_ok"]], 0], 0],
                    ['==', [call, "rt_acr_upb_accept_kind", h], 0]
                ],
                [ret, 0]
            ],
            [
                'let',
                [[sb, i64, [call, "rt_acr_reactor_lock_home", fd]]],
                [
                    'let*',
                    [
                        [r, i64, [call, "rt_acr_upb_accept_ring_locked", sb]],
                        [a, i64, ['if', ['==', r, 0], 0, [call, "rt_acr_upb_accept_state", r, fd]]]
                    ],
                    ['if', ['==', a, 0], [progn, ['call-void', "rt_spin_unlock", sb], [ret, 0]]],
                    [
                        'let',
                        [[bits, i64, [load, i64, ['i64->ptr', a], 32]], [id, i64, [load, i64, ['i64->ptr', a], 24]]],
                        [
                            'if',
                            ['or', ['==', id, 0], ['==', ['and', bits, 1], 0]],
                            [
                                progn,
                                ['call-void', "rt_acr_upb_accept_drop_locked", sb, r, a],
                                ['call-void', "rt_spin_unlock", sb],
                                [ret, 0]
                            ]
                        ],
                        [store, i64, ['i64->ptr', a], 32, ['or', bits, 2]],
                        ['call-void', "rt_acr_upb_accept_clear_locked", r, a],
                        [
                            'if',
                            ['==', ['and', bits, 16], 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', r], 4152, ['+', [load, i64, ['i64->ptr', r], 4152], 1]],
                                [call, "rt_acr_uring_cancel_token_locked", r, id]
                            ]
                        ]
                    ],
                    ['call-void', "rt_spin_unlock", sb]
                ],
                ['call-void', "rt_acr_uring_close_sync", sb, 0, 1],
                [tailcall, "rt_acr_upb_accept_await", sb, fd]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_await",
            [[sb, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [cw, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]],
                    [ts, i64, ['ptr->i64', [alloca, 16]]],
                    [tries, i64, 0]
                ],
                [store, i64, ['i64->ptr', ts], 0, 0],
                [store, i64, ['i64->ptr', ts], 8, 20000],
                [
                    while,
                    ['==', 1, 1],
                    ['call-void', "rt_spin_lock", sb],
                    [
                        'let*',
                        [
                            [r, i64, [call, "rt_acr_upb_accept_ring_locked", sb]],
                            [a, i64, ['if', ['==', r, 0], 0, [call, "rt_acr_upb_accept_state", r, fd]]]
                        ],
                        [
                            'if',
                            ['or', ['==', a, 0], ['==', [load, i64, ['i64->ptr', a], 24], 0]],
                            [
                                progn,
                                ['if', ['!=', a, 0], ['call-void', "rt_acr_upb_accept_drop_locked", sb, r, a]],
                                ['call-void', "rt_spin_unlock", sb],
                                [ret, 0]
                            ]
                        ],
                        [
                            'if',
                            ['>=', tries, 64],
                            [
                                progn,
                                ['sys-void', shutdown, fd, 2],
                                [store, i64, ['i64->ptr', a], 32, ['or', [load, i64, ['i64->ptr', a], 32], 8]],
                                ['call-void', "rt_acr_uring_kick", sb],
                                ['call-void', "rt_spin_unlock", sb],
                                [ret, 1]
                            ]
                        ]
                    ],
                    ['call-void', "rt_spin_unlock", sb],
                    ['if', ['==', ['and', tries, 15], 0], ['call-void', "rt_acr_uring_kick", sb]],
                    ['if', ['!=', cw, 0], ['call-void', "rt_acr_reactor_poll_shard", cw, 0, 0, 0, 0]],
                    ['if', ['>', tries, 8], ['sys-void', nanosleep, ts, 0]],
                    ['set!', tries, ['+', tries, 1]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_retire_locked",
            [[sb, i64], [r, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[a, i64, [load, i64, ['i64->ptr', r], 4104]], [wake, i64, wake0]],
                ['if', ['==', a, 0], [ret, wake]],
                [
                    'let',
                    [[tailp, i64, [load, i64, ['i64->ptr', r], 64]], [headp, i64, [load, i64, ['i64->ptr', r], 56]]],
                    ['store-rel', i32, ['i64->ptr', tailp], 0, ['load-acq', i32, ['i64->ptr', headp], 0]],
                    [
                        while,
                        ['!=', a, 0],
                        [
                            'let*',
                            [
                                [fd, i64, [load, i64, ['i64->ptr', a], 16]],
                                [id, i64, [load, i64, ['i64->ptr', a], 24]],
                                [tail, i64, [zext, i64, ['load-acq', i32, ['i64->ptr', headp], 0]]]
                            ],
                            [
                                'if',
                                ['and', ['!=', id, 0], ['!=', ['and', [load, i64, ['i64->ptr', a], 32], 1], 0]],
                                [
                                    progn,
                                    ['call-void', "rt_acr_uring_sqe", r, tail, 14, -1, id, ['xor', id, -1]],
                                    ['store-rel', i32, ['i64->ptr', tailp], 0, [trunc, i32, ['+', tail, 1]]],
                                    ['set!', wake, [call, "rt_acr_upb_accept_retire_cancel_locked", sb, r, wake]],
                                    ['store-rel', i32, ['i64->ptr', tailp], 0, ['load-acq', i32, ['i64->ptr', headp], 0]]
                                ]
                            ],
                            [
                                'let-mv',
                                [[w, i64], ['_taken', i64]],
                                [call, "rt_acr_upb_accept_deliver_locked", sb, fd, -1000, 1, wake],
                                ['set!', wake, w]
                            ]
                        ],
                        ['set!', a, [load, i64, ['i64->ptr', a], 0]]
                    ]
                ],
                ['set!', wake, [call, "rt_acr_upb_accept_drain_locked", sb, r, wake, 6]],
                [
                    while,
                    ['!=', [load, i64, ['i64->ptr', r], 4104], 0],
                    ['call-void', "rt_acr_upb_accept_save_locked", sb, r, [load, i64, ['i64->ptr', r], 4104]]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_save_locked",
            [[sb, i64], [r, i64], [a, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[h, i64, [load, i64, ['i64->ptr', a], 56]], [lk, i64, [call, "rt_acr_tcp_fd_lock_ptr", h]]],
                ['call-void', "rt_spin_lock", lk],
                [
                    'let',
                    [[ep, i64, [call, "rt_acr_tcp_fd_slot_locked", h]]],
                    [
                        'if',
                        ['and', ['!=', ep, 0], ['==', [load, i64, ['i64->ptr', ep], 24], 0]],
                        [
                            progn,
                            ['call-void', "rt_acr_upb_accept_detach_locked", r, a],
                            [
                                'let',
                                [[old, i64, [load, i64, ['i64->ptr', ep], 32]]],
                                [
                                    'if',
                                    ['==', old, 0],
                                    ['store-rel', i64, ['i64->ptr', ep], 32, a],
                                    [
                                        progn,
                                        [
                                            'let',
                                            [[fd, i64, [call, "rt_acr_upb_accept_pop_locked", r, a]]],
                                            [
                                                while,
                                                ['>=', fd, 0],
                                                ['call-void', "rt_acr_upb_accept_push_locked", 0, old, fd],
                                                ['set!', fd, [call, "rt_acr_upb_accept_pop_locked", r, a]]
                                            ]
                                        ],
                                        ['sys-void', munmap, a, 266240]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_spin_unlock", lk],
                            [ret]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", lk],
                ['call-void', "rt_acr_upb_accept_drop_locked", sb, r, a]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_retire_cancel_locked",
            [[sb, i64], [r, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wake, i64, wake0]],
                [
                    while,
                    ['!=', [call, "rt_acr_uring_pending", r], 0],
                    [
                        'let',
                        [[rc, i64, [call, "rt_acr_uring_enter", r, 1, 0, 1, 0, 0]]],
                        ['set!', wake, [call, "rt_acr_upb_accept_drain_locked", sb, r, wake, 2]],
                        ['if', ['and', ['<', rc, 0], ['!=', rc, -4], ['!=', rc, -16], ['!=', rc, -11]], [break]]
                    ]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_upb_accept_drain_locked",
            [[sb, i64], [r, i64], [wake0, i64], [mask, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[wake, i64, wake0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        while,
                        ['!=', [call, "rt_acr_uring_cq_ready", r], 0],
                        ['set!', wake, [call, "rt_acr_uring_harvest_locked", sb, r, wake]]
                    ],
                    ['if', ['==', ['and', [call, "rt_acr_uring_needs_enter", r], mask], 0], [ret, wake]],
                    [
                        'let',
                        [[rc, i64, [call, "rt_acr_uring_enter", r, 0, 0, 1, 0, 0]]],
                        [
                            'if',
                            ['and', ['<', rc, 0], ['!=', rc, -4], ['!=', rc, -16], ['!=', rc, -11]],
                            [
                                progn,
                                [
                                    while,
                                    ['!=', [call, "rt_acr_uring_cq_ready", r], 0],
                                    ['set!', wake, [call, "rt_acr_uring_harvest_locked", sb, r, wake]]
                                ],
                                [ret, wake]
                            ]
                        ]
                    ]
                ],
                [ret, wake]
            ]
        ]
    ].

%% Emit ordinary SEND/RECV SQE staging without touching SEND_ZC ownership or test state.
%% The zero-copy variant shares the same SQ layout but publishes an independent slab.
% local
xa_acr_upb_put_sqe_form(Zc) ->
    [routine, case al_truthy(Zc) of
    true -> "rt_acr_upb_put_zc_sqe";
    false -> "rt_acr_upb_put_sqe"
end, [[r, i64], [id, i64], [w, i64], [ms, i64]], '->', [i64], [attrs, noguard], ['if', ['and', ['>=', [call, "rt_acr_uring_pending", r], [call, "rt_acr_uring_batch_limit", r]], ['==', [call, "rt_acr_uring_flush_locked", r], 0]], [ret, 0]], (['let*'] ++ [[[st, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 64]]], [tail, i64, [zext, i64, [load, i32, st, 0]]], [slot, i64, ['and', tail, [load, i64, ['i64->ptr', r], 80]]], [p, ptr, ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 24], [shl, slot, 6]]]]]] ++ case al_truthy(Zc) of
    true -> [['call-void', "rt_acr_zc_publish", r, id, w]];
    false -> nil
end ++ [[store, i64, p, 0, ['or', case al_truthy(Zc) of
    true -> 524335;
    false -> ['if', ['!=', ms, 0], 204827, 26]
end, [shl, ['-', ['and', id, 131071], 1], 32]]]] ++ [[store, i64, p, 8, 0]] ++ [[store, i64, p, 16, ['if', ['!=', ms, 0], 0, [load, i64, ['i64->ptr', w], 184]]]] ++ [[store, i64, p, 24, ['if', ['!=', ms, 0], 0, ['or', [load, i64, ['i64->ptr', w], 192], [shl, 16384, 32]]]]] ++ [[store, i64, p, 32, id]] ++ [[store, i64, p, 40, ms]] ++ [[store, i64, p, 48, 0]] ++ [[store, i64, p, 56, 0]] ++ [[store, i32, ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 72], [shl, slot, 2]]], 0, [trunc, i32, slot]]] ++ [['store-rel', i32, st, 0, [trunc, i32, ['+', tail, 1]]]] ++ [['let', [[off, i64, ['if', ['!=', ms, 0], 320, 328]]], [store, i64, ['i64->ptr', r], off, ['+', [load, i64, ['i64->ptr', r], off], 1]]]] ++ case al_truthy(Zc) of
    true ->
        [
            [
                'if',
                ['!=', [load, i64, ['i64->ptr', r], 4320], 0],
                [
                    progn,
                    ['if', ['!=', [load, i64, ['i64->ptr', r], 4320], 3], [call, "rt_acr_uring_flush_locked", r]],
                    ['store-rel', i64, ['i64->ptr', r], 216, 1],
                    [ret, 0]
                ]
            ]
        ];
    false -> nil
end ++ [[ret, 1]])].

%% Return the SQE and stash routines, including the forget hook for a closing fd.
% local
xa_acr_upb_stash_routines() ->
    [[routine, "rt_acr_upb_sqe_locked", [[r, i64], [id, i64], [w, i64]], '->', [i64], [attrs, noguard], ['if', ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0], [ret, 0]], ['let', [[kind, i64, [shr, id, 60]]], ['if', ['==', kind, 6], [progn, ['if', ['!=', [load, i64, ['i64->ptr', [call, "rt_acr_upb_ent", r, ['-', ['and', id, 131071], 1]]], 0], id], [ret, 1]], [store, i64, ['i64->ptr', r], 192, ['+', [load, i64, ['i64->ptr', r], 192], 1]], [tailcall, "rt_acr_upb_put_sqe", r, id, w, 1]]], ['if', ['==', kind, 4], ['if', ['u>', ['and', id, 131071], 65536], [tailcall, "rt_acr_upb_accept_sqe_locked", r, id], [tailcall, "rt_acr_upb_put_sqe", r, id, w, 0]]], ['if', ['==', kind, 5], [tailcall, "rt_acr_udp_stage", r, id]], [tailcall, "rt_acr_upb_put_zc_sqe", r, id, w, 0]]], xa_acr_upb_put_sqe_form(nil), xa_acr_upb_put_sqe_form(true), [routine, "rt_acr_upb_push_locked", [[r, i64], [e, i64], [bid, i64], [n, i64]], '->', nil, [attrs, noguard], ['let*', [[meta, i64, ['+', [load, i64, ['i64->ptr', r], 4064], 4096]], [m, i64, ['+', meta, [shl, bid, 3]]], [tail, i64, [zext, i64, [load, i32, ['i64->ptr', e], 12]]]], [store, i32, ['i64->ptr', m], 0, [trunc, i32, 0]], [store, i32, ['i64->ptr', m], 4, [trunc, i32, n]], ['if', ['!=', tail, 0], [store, i32, ['i64->ptr', ['+', meta, [shl, ['-', tail, 1], 3]]], 0, [trunc, i32, ['+', bid, 1]]], [store, i32, ['i64->ptr', e], 8, [trunc, i32, ['+', bid, 1]]]], [store, i32, ['i64->ptr', e], 12, [trunc, i32, ['+', bid, 1]]]]], [routine, "rt_acr_upb_take_locked", [[r, i64], [e, i64], [dst, i64], [max, i64]], '->', [i64], [attrs, noguard], ['let', [[got, i64, 0], [meta, i64, ['+', [load, i64, ['i64->ptr', r], 4064], 4096]], [base, i64, [load, i64, ['i64->ptr', r], 4072]]], [while, ['and', ['<', got, max], ['!=', [load, i32, ['i64->ptr', e], 8], [trunc, i32, 0]]], ['let*', [[bid, i64, ['-', [zext, i64, [load, i32, ['i64->ptr', e], 8]], 1]], [m, i64, ['+', meta, [shl, bid, 3]]], [off, i64, [load, i64, ['i64->ptr', e], 16]], [left, i64, ['-', [zext, i64, [load, i32, ['i64->ptr', m], 4]], off]], [k, i64, ['if', ['>', left, ['-', max, got]], ['-', max, got], left]]], ['if', ['>', k, 0], [memcpy, ['i64->ptr', ['+', dst, got]], ['i64->ptr', ['+', ['+', base, [shl, bid, 12]], off]], k]], ['set!', got, ['+', got, k]], ['if', ['==', k, left], [progn, [store, i32, ['i64->ptr', e], 8, [load, i32, ['i64->ptr', m], 0]], ['if', ['==', [load, i32, ['i64->ptr', e], 8], [trunc, i32, 0]], [store, i32, ['i64->ptr', e], 12, [trunc, i32, 0]]], [store, i64, ['i64->ptr', e], 16, 0], ['call-void', "rt_acr_upb_recycle_locked", r, bid]], [store, i64, ['i64->ptr', e], 16, ['+', off, k]]]]], [ret, got]]], [routine, "rt_acr_upb_forget_locked", [[sb, i64], [r, i64], [fd, i64]], '->', [i64], [attrs, noguard], ['if', ['or', ['==', [load, i64, ['i64->ptr', r], 4064], 0], ['u>=', fd, 65536]], [ret, 0]], ['let*', [[e, i64, [call, "rt_acr_upb_ent", r, fd]], [id, i64, [load, i64, ['i64->ptr', e], 0]], [meta, i64, ['+', [load, i64, ['i64->ptr', r], 4064], 4096]]], [while, ['!=', [load, i32, ['i64->ptr', e], 8], [trunc, i32, 0]], ['let', [[bid, i64, ['-', [zext, i64, [load, i32, ['i64->ptr', e], 8]], 1]]], [store, i32, ['i64->ptr', e], 8, [load, i32, ['i64->ptr', ['+', meta, [shl, bid, 3]]], 0]], ['call-void', "rt_acr_upb_recycle_locked", r, bid]]], [store, i64, ['i64->ptr', e], 0, 0], [store, i64, ['i64->ptr', e], 8, 0], [store, i64, ['i64->ptr', e], 16, 0], [store, i64, ['i64->ptr', e], 24, 0], ['if', ['!=', id, 0], [progn, [store, i64, ['i64->ptr', r], 208, ['+', [load, i64, ['i64->ptr', r], 208], 1]], [store, i64, ['i64->ptr', r], 360, ['+', [load, i64, ['i64->ptr', r], 360], 1]], ['if', ['==', [call, "rt_acr_uring_cancel_token_locked", r, id], 0], [ret, 2]], ['if', ['!=', [call, "rt_acr_uring_local_p", sb], 0], [ret, 1]], [store, i64, ['i64->ptr', r], 248, ['+', [load, i64, ['i64->ptr', r], 248], 1]], ['call-void', "rt_acr_uring_kick", sb]]], [ret, 0]]]].

%% Return the completion-side routines: multishot RECV and SEND CQE delivery, SEND
%% cancellation and ring teardown. Each keeps kernel-visible memory reserved until it is safe.
% local
xa_acr_upb_cqe_routines() ->
    [
        [
            routine,
            "rt_acr_upb_dirty_mark_locked",
            [[r, i64], [fd, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[e, i64, [call, "rt_acr_upb_ent", r, fd]]],
                ['if', ['!=', ['and', [load, i64, ['i64->ptr', e], 16], -4294967296], 0], [ret]],
                [
                    'let',
                    [[tail, i64, [load, i64, ['i64->ptr', r], 4216]]],
                    [
                        'if',
                        ['==', tail, 0],
                        [store, i64, ['i64->ptr', r], 4208, ['+', fd, 1]],
                        [
                            'let',
                            [[te, i64, [call, "rt_acr_upb_ent", r, ['-', tail, 1]]]],
                            [
                                store,
                                i64,
                                ['i64->ptr', te],
                                16,
                                ['or', ['and', [load, i64, ['i64->ptr', te], 16], 4294967295], [shl, ['+', fd, 2], 32]]
                            ]
                        ]
                    ],
                    [store, i64, ['i64->ptr', r], 4216, ['+', fd, 1]],
                    [
                        store,
                        i64,
                        ['i64->ptr', e],
                        16,
                        ['or', ['and', [load, i64, ['i64->ptr', e], 16], 4294967295], [shl, 1, 32]]
                    ]
                ]
            ]
        ],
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
                ['call-void', "rt_acr_upb_dirty_mark_locked", r, fd],
                [ret, wake0]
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
                [store, i64, ['i64->ptr', e], 16, ['and', [load, i64, ['i64->ptr', e], 16], 4294967295]],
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
            "rt_acr_upb_flush_dirty_locked",
            [[sb, i64], [r, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', [load, i64, ['i64->ptr', r], 4064], 0], [ret, wake0]],
            [
                'let',
                [[wake, i64, wake0]],
                [
                    while,
                    ['!=', [load, i64, ['i64->ptr', r], 4208], 0],
                    [
                        'let*',
                        [
                            [cur, i64, [load, i64, ['i64->ptr', r], 4208]],
                            [fd, i64, ['-', cur, 1]],
                            [e, i64, [call, "rt_acr_upb_ent", r, fd]],
                            [code, i64, ['and', [shr, [load, i64, ['i64->ptr', e], 16], 32], 4294967295]],
                            [next, i64, ['if', ['<=', code, 1], 0, ['-', code, 1]]]
                        ],
                        [store, i64, ['i64->ptr', e], 16, ['and', [load, i64, ['i64->ptr', e], 16], 4294967295]],
                        [store, i64, ['i64->ptr', r], 4208, next],
                        ['if', ['==', next, 0], [store, i64, ['i64->ptr', r], 4216, 0]],
                        ['set!', wake, [call, "rt_acr_upb_deliver_locked", sb, r, fd, wake]]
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
            [
                'let',
                [[kind, i64, [shr, id, 60]], [rc, i64, res]],
                ['if', ['==', kind, 6], [tailcall, "rt_acr_upb_ms_cqe_locked", sb, r, id, res, flags, wake0]],
                [
                    'if',
                    ['==', kind, 4],
                    [
                        'if',
                        ['u>', ['and', id, 131071], 65536],
                        [tailcall, "rt_acr_upb_accept_cqe_locked", sb, r, id, res, flags, wake0]
                    ],
                    [
                        'if',
                        ['==', kind, 5],
                        [tailcall, "rt_acr_udp_cqe", sb, r, id, res, flags, wake0],
                        [
                            progn,
                            ['set!', rc, [call, "rt_acr_zc_cqe", r, id, res, flags]],
                            ['if', ['!=', ['and', flags, 8], 0], [ret, wake0]]
                        ]
                    ]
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
                    [store, i64, ['i64->ptr', w], 48, ['if', ['and', ['<', w0, 0], ['<=', rc, 0]], -125, rc]],
                    [store, i64, ['i64->ptr', w], 176, flags],
                    [store, i64, ['i64->ptr', w], 0, wake0],
                    [ret, w]
                ]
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
            [store, i64, ['i64->ptr', r], 4304, 1],
            ['call-void', "rt_acr_p3_discard_sq", r],
            [
                'let*',
                [[wake1, i64, [call, "rt_acr_upb_accept_retire_locked", sb, r, wake0]]],
                ['set!', wake1, [call, "rt_acr_p3_retire", sb, r, wake1]],
                [
                    'let*',
                    [
                        [whd, i64, ['+', sb, 24]],
                        [wake, i64, [call, "rt_acr_uring_harvest_locked", sb, r, wake1]],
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
                                        [kind, i64, [load, i64, ['i64->ptr', w], 112]],
                                        [
                                            got,
                                            i64,
                                            [
                                                'if',
                                                ['!=', kind, 4],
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
                                        ['end', i64, ['if', ['or', ['>', got, 0], ['!=', kind, 4]], 0, [load, i64, ['i64->ptr', e], 24]]]
                                    ],
                                    ['if', ['!=', 'end', 0], [store, i64, ['i64->ptr', e], 24, 0]],
                                    ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                                    [
                                        store,
                                        i64,
                                        ['i64->ptr', w],
                                        48,
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', kind, 3],
                                                ['==', [load, i64, ['i64->ptr', w], 152], 47],
                                                ['!=', [call, "rt_acr_zc_owned_p", r, [load, i64, ['i64->ptr', w], 104]], 0]
                                            ],
                                            -5,
                                            ['if', ['>', got, 0], got, ['if', ['==', 'end', 1], -2000, ['if', ['!=', 'end', 0], 'end', -1000]]]
                                        ]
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
                ['==', which, 36],
                [ret, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_accept_ok"]], 0]]
            ],
            ['if', ['==', which, 40], [tailcall, "rt_acr_upb_stg_cached"]],
            [
                'if',
                ['==', which, 41],
                [ret, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_upb_stg_miss"]], 0]]
            ],
            ['if', ['==', which, 42], [ret, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_msg_cnt"]], 0]]],
            [
                'if',
                ['or', ['and', ['>=', which, 43], ['<=', which, 52]], ['==', which, 55], ['==', which, 56]],
                [tailcall, "rt_acr_p3_stat_read", which]
            ],
            [
                'if',
                [
                    'or',
                    ['u>', which, 58],
                    ['and', ['u>', which, 39], ['u<', which, 53]],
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
                                [
                                    'and',
                                    ['or', ['==', which, 54], ['==', which, 57], ['==', which, 58]],
                                    ['!=', r, 0],
                                    ['>', [load, i64, ['i64->ptr', r], 160], 0]
                                ],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', r], 4320, ['if', ['==', which, 54], 1, ['-', which, 55]]],
                                    ['set!', n, ['+', n, 1]]
                                ]
                            ],
                            [
                                'if',
                                [
                                    'and',
                                    ['or', ['==', which, 26], ['==', which, 53]],
                                    ['!=', r, 0],
                                    ['>', [load, i64, ['i64->ptr', r], 160], 0]
                                ],
                                [
                                    progn,
                                    ['if', ['==', which, 53], [store, i64, ['i64->ptr', r], 4312, 1]],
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
                            ],
                            [
                                'if',
                                ['and', ['>=', which, 27], ['<', which, 40], ['!=', r, 0]],
                                [
                                    'if',
                                    ['or', ['==', which, 37], ['==', which, 39]],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', r], 4232, ['if', ['==', which, 39], 2, 1]],
                                        ['set!', n, ['+', n, 1]]
                                    ],
                                    ['set!', n, ['+', n, [call, "rt_acr_upb_accept_stat_locked", r, which]]]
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

%% Return the actor-side routing routines that acquire and enable the home ring.
% local
xa_acr_upb_begin_routines() ->
    [
        [
            routine,
            "rt_acr_upb_begin",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_acr_upb_begin_mode", fd, 1]
        ],
        [
            routine,
            "rt_acr_upb_begin_mode",
            [[fd, i64], [persist, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>=', fd, 65536], [ret, 0]],
            ['call-void', "rt_acr_reactor_ensure"],
            [
                'let',
                [[sb, i64, [call, "rt_acr_reactor_lock_route", fd, persist]]],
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
                            'and',
                            ['!=', r, 0],
                            ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                            ['==', [load, i64, ['i64->ptr', r], 232], 0],
                            ['>=', [load, i64, ['i64->ptr', r], 160], 0],
                            ['!=', ['and', [load, i64, ['i64->ptr', r], 240], 8192], 0]
                        ],
                        [call, "rt_acr_uring_enable_locked", r]
                    ],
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
        ]
    ].

%% Return the actor-side parking, token allocation, stream check and waiter fill routines.
% local
xa_acr_upb_op_routines() ->
    [
        [
            routine,
            "rt_acr_upb_park",
            [[sb, i64], [w, i64], [subtype, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_acr_upb_park_wk", sb, w, subtype, 0]
        ],
        [
            routine,
            "rt_acr_upb_park_wk",
            [[sb, i64], [w, i64], [subtype, i64], [wk, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [r, i64, [load, i64, ['i64->ptr', sb], 48]],
                    [act, i64, [load, i64, ['i64->ptr', w], 40]],
                    [dl, i64, [load, i64, ['i64->ptr', w], 32]],
                    [kind, i64, [load, i64, ['i64->ptr', w], 112]],
                    [op, i64, ['if', ['==', kind, 3], 1, 0]],
                    [owner, i64, [load, i64, ['i64->ptr', sb], 64]],
                    [
                        cw,
                        i64,
                        [
                            'if',
                            ['and', ['==', op, 0], ['!=', owner, 0]],
                            [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0],
                            0
                        ]
                    ],
                    [
                        local,
                        i64,
                        ['if', ['and', ['!=', cw, 0], ['==', ['+', [load, i64, ['i64->ptr', cw], 72], 1], owner]], 1, 0]
                    ],
                    [
                        defer_rel,
                        i64,
                        [
                            'if',
                            [
                                'and',
                                ['!=', local, 0],
                                ['or', ['==', kind, 4], ['==', kind, 6]],
                                ['>=', [load, i64, ['i64->ptr', w], 144], 50000000]
                            ],
                            1,
                            0
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2],
                    [
                        progn,
                        [
                            'if',
                            ['==', kind, 8],
                            ['call-void', "rt_acr_udp_wait_cancelled", sb, [load, i64, ['i64->ptr', w], 16]]
                        ],
                        ['call-void', "rt_acr_upb_unlock_wake", sb, wk],
                        [ret, -4]
                    ]
                ],
                [
                    'if',
                    ['==', [call, "rt_acr_tcp_fd_live_p", ['-', [load, i64, ['i64->ptr', w], 64], 1]], 0],
                    [
                        progn,
                        [
                            'if',
                            ['==', kind, 8],
                            ['call-void', "rt_acr_udp_wait_cancelled", sb, [load, i64, ['i64->ptr', w], 16]]
                        ],
                        ['call-void', "rt_acr_upb_unlock_wake", sb, wk],
                        [ret, -9]
                    ]
                ],
                ['if', ['!=', defer_rel, 0], [progn, ['set!', dl, 0], [store, i64, ['i64->ptr', w], 32, 0]]],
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
                        [[tok, i64, [call, "rt_acr_upb_token_locked", r, [load, i64, ['i64->ptr', w], 16], subtype]]],
                        ['if', ['==', tok, 0], [progn, ['call-void', "rt_acr_upb_unlock_wake", sb, wk], [ret, -1000]]],
                        [store, i64, ['i64->ptr', w], 104, tok]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', act], 216, 0],
                [
                    'if',
                    ['and', ['!=', dl, 0], ['<', [call, "rt_acr_reactor_heap_push", sb, w], 0]],
                    [
                        progn,
                        [
                            'if',
                            ['==', kind, 8],
                            ['call-void', "rt_acr_udp_wait_cancelled", sb, [load, i64, ['i64->ptr', w], 16]]
                        ],
                        ['call-void', "rt_acr_upb_unlock_wake", sb, wk],
                        [ret, -12]
                    ]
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
                        ['call-void', "rt_acr_upb_unlock_wake", sb, wk],
                        [ret, -1000]
                    ]
                ],
                ['call-void', "rt_acr_reactor_link_locked", ['+', sb, 24], w],
                [
                    'if',
                    ['!=', op, 0],
                    [store, i64, ['i64->ptr', r], 368, ['+', [load, i64, ['i64->ptr', r], 368], 1]]
                ],
                [
                    'if',
                    ['!=', defer_rel, 0],
                    [
                        progn,
                        [
                            'let',
                            [[sbf, i64, [load, i64, ['i64->ptr', sb], 80]]],
                            [
                                'if',
                                ['==', ['and', sbf, 2], 0],
                                [
                                    'let',
                                    [[stc, i64, [load, i64, ['i64->ptr', cw], 48]]],
                                    [
                                        'if',
                                        ['==', [load, i64, ['i64->ptr', ['+', stc, 127512]], 0], 0],
                                        [
                                            'let',
                                            [[ln, i64, [load, i64, ['i64->ptr', ['+', stc, 126464]], 0]]],
                                            [store, i64, ['i64->ptr', ['+', stc, 127512]], 0, ['if', ['>', ln, 0], ln, 1]]
                                        ]
                                    ],
                                    ['store-rel', i64, ['i64->ptr', sb], 80, ['or', sbf, 2]]
                                ]
                            ]
                        ],
                        ['store-rel', i64, ['i64->ptr', sb], 0, 0]
                    ],
                    ['call-void', "rt_acr_reactor_publish_wait", sb, owner, dl, 2]
                ],
                ['if', ['!=', wk, 0], ['call-void', "rt_acr_reactor_wake_list", wk]],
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
            [[r, i64], [fd, i64], [kind, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[gen, i64, ['+', [load, i64, ['i64->ptr', r], 128], 1]]],
                ['if', ['>=', gen, 8796093022208], [progn, ['store-rel', i64, ['i64->ptr', r], 216, 1], [ret, 0]]],
                [store, i64, ['i64->ptr', r], 128, gen],
                [ret, ['or', ['or', [shl, ['+', 4, kind], 60], [shl, gen, 17]], ['+', fd, 1]]]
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
                            ['==', [load, i64, ['i64->ptr', ['+', tbl, [shl, ['and', th, 1048575], 6]]], 24], 1]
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
                    [wk, i64, 0]
                ],
                [
                    'if',
                    [
                        'and',
                        ['!=', local, 0],
                        ['!=', [load, i64, ['i64->ptr', e], 0], 0],
                        ['==', [load, i32, ['i64->ptr', e], 8], [trunc, i32, 0]],
                        ['==', [load, i64, ['i64->ptr', e], 24], 0],
                        ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0]
                    ],
                    [
                        progn,
                        [
                            'if',
                            [
                                'and',
                                ['==', [call, "rt_acr_uring_cq_ready", r], 0],
                                ['!=', [call, "rt_acr_uring_needs_enter", r], 0]
                            ],
                            ['call-void', "rt_acr_uring_wait", r, 0]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['!=', [call, "rt_acr_uring_cq_ready", r], 0],
                                ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0]
                            ],
                            ['set!', wk, [call, "rt_acr_uring_harvest_locked", sb, r, 0]]
                        ]
                    ]
                ],
                [
                    'let',
                    [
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
                        [progn, ['call-void', "rt_acr_upb_unlock_wake", sb, wk], [ret, -1000]]
                    ],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', e], 0], 0],
                        [
                            'let',
                            [
                                [tok, i64, ['if', ['==', local, 0], 0, [call, "rt_acr_upb_token_locked", r, fd, 2]]],
                                [sp, i64, [call, "rt_acr_reactor_fdst_ptr", fd]]
                            ],
                            [
                                'if',
                                ['or', ['==', tok, 0], ['==', [call, "rt_acr_uring_enqueue_locked", r, tok, 0], 0]],
                                [progn, ['call-void', "rt_acr_upb_unlock_wake", sb, wk], [ret, -1000]]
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
                    [tailcall, "rt_acr_upb_park_wk", sb, w, 0, wk]
                ]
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
                [store, i64, ['i64->ptr', w], 192, ['if', ['>', max_b, 65536], 65536, max_b]],
                ['if', ['==', tmo_ms, 0], [store, i64, ['i64->ptr', w], 32, -1]],
                [
                    'if',
                    ['and', ['==', ['and', sbl, 1], 0], ['!=', rel, 0]],
                    [
                        'let',
                        [[now, i64, [call, "rt_acr_now_ns"]]],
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
                            [shl, ['and', th, 1048575], 6]
                        ]
                    ]
                ],
                [
                    'if',
                    ['and', ['==', rc, -2000], ['!=', ['and', ['load-acq', i64, ['i64->ptr', tslot], 8], 2097152], 0]],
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
            "rt_acr_upb_read_staged",
            [[th, i64], [fd, i64], [stg, i64], [limit, i64], [tmo_ms, i64]],
            '->',
            [val],
            [
                'let',
                [[rc, i64, [call, "rt_acr_upb_spill_take", th, stg, limit]]],
                ['if', ['!=', rc, 0], [tailcall, "rt_acr_upb_read_result", th, rc, stg]],
                [
                    'let',
                    [[sbl, i64, [call, "rt_acr_upb_begin", fd]]],
                    [
                        'if',
                        ['!=', sbl, 0],
                        [
                            'let',
                            [
                                [w, i64, ['ptr->i64', [alloca, 208]]],
                                [
                                    tslot,
                                    i64,
                                    [
                                        '+',
                                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                                        [shl, ['and', th, 1048575], 6]
                                    ]
                                ]
                            ],
                            [store, i64, ['i64->ptr', tslot], 16, 0],
                            ['set!', rc, [call, "rt_acr_upb_ring_read", sbl, w, fd, th, stg, limit, tmo_ms]],
                            [
                                'if',
                                ['and', ['!=', rc, -1000], ['!=', rc, -105]],
                                [tailcall, "rt_acr_upb_read_result", th, rc, stg]
                            ]
                        ]
                    ]
                ],
                ['set!', rc, [call, "rt_acr_upb_spill_take", th, stg, limit]],
                ['if', ['!=', rc, 0], [tailcall, "rt_acr_upb_read_result", th, rc, stg]],
                [ret, ['fix-word', 0]]
            ]
        ],
        [
            routine,
            "rt_acr_upb_read_large",
            [[th, i64], [fd, i64], [limit, i64], [tmo_ms, i64]],
            '->',
            [val],
            [
                'let',
                [[stg, i64, ['ptr->i64', [alloca, 65536]]]],
                [ret, [call, "rt_acr_upb_read_staged", th, fd, stg, limit, tmo_ms]]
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
                'let',
                [[sbuf, i64, ['ptr->i64', [alloca, 4096]]]],
                [
                    'if',
                    ['>', max_b, 4096],
                    [
                        'let',
                        [[floor, i64, ['tc-load', 'stack-limit']], [limit, i64, ['if', ['>', max_b, 65536], 65536, max_b]]],
                        [
                            'if',
                            ['and', ['!=', floor, 0], ['u>', sbuf, ['+', floor, 98304]]],
                            [tailcall, "rt_acr_upb_read_large", th, fd, limit, tmo_ms]
                        ],
                        [
                            'let',
                            [[m, i64, [call, "rt_acr_upb_stg_get"]]],
                            [
                                'if',
                                ['!=', m, 0],
                                [
                                    'let',
                                    [[v, val, [call, "rt_acr_upb_read_staged", th, fd, m, limit, tmo_ms]]],
                                    ['call-void', "rt_acr_upb_stg_put", m],
                                    [ret, v]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    ret,
                    [call, "rt_acr_upb_read_staged", th, fd, sbuf, ['if', ['>', max_b, 4096], 4096, max_b], tmo_ms]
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
                'let*',
                [
                    [tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]],
                    [hi0, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_hi"]], 0]],
                    [hi, i64, ['if', ['u>', hi0, 1048576], 1048576, hi0]],
                    [i, i64, 0]
                ],
                ['if', ['or', ['==', tbl, 0], ['==', [load, i64, ['i64->ptr', r], 4064], 0]], [ret]],
                [
                    while,
                    ['<', i, hi],
                    [
                        'let*',
                        [
                            [ep, i64, ['+', tbl, [shl, i, 6]]],
                            [fd, i64, ['-', ['and', ['load-acq', i64, ['i64->ptr', ep], 8], 2097151], 1]]
                        ],
                        [
                            'if',
                            ['and', ['>=', fd, 0], ['u<', fd, 65536]],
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
                    [
                        'or',
                        ['!=', ['and', [load, i64, ['i64->ptr', ep], 8], 2097151], ['+', fd, 1]],
                        ['!=', [load, i64, ['i64->ptr', ep], 24], 1]
                    ],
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
                            [shl, ['and', th, 1048575], 6]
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
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[kind, i64, [load, i64, ['i64->ptr', ep], 24]], [p, i64, [load, i64, ['i64->ptr', ep], 32]]],
                [store, i64, ['i64->ptr', ep], 32, 0],
                [store, i64, ['i64->ptr', ep], 40, 0],
                [
                    'if',
                    ['==', kind, 0],
                    [
                        'if',
                        ['!=', p, 0],
                        [progn, ['call-void', "rt_acr_upb_accept_clear_locked", 0, p], ['sys-void', munmap, p, 266240]]
                    ],
                    [
                        'if',
                        ['u>', p, 1],
                        [
                            'if',
                            ['==', kind, 2],
                            ['call-void', "rt_acr_udp_free_fifo", p],
                            ['sys-void', munmap, p, [load, i64, ['i64->ptr', p], 0]]
                        ]
                    ]
                ]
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
                            [shl, ['and', sh, 1048575], 6]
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

%% Return the staging slab pool: a lock-free array of up to 128 cached 64 KiB mappings (default 4 MiB, set by
%% ALIEN_ACR_URING_SEND_POOL_CAP in bytes, 0 disables) so > 4 KiB io_uring writes and large reads map nothing per call.
% local
xa_acr_upb_stg_routines() ->
    [
        [
            routine,
            "rt_acr_upb_stg_get",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [n, i64, ['-', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_upb_stg_cap"]], 0], 1]],
                    [base, i64, ['sym-addr', "acr_upb_stg_slots"]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, n],
                    [
                        'let',
                        [[sp, i64, ['+', base, [shl, i, 3]]]],
                        [
                            'if',
                            ['!=', ['load-acq', i64, ['i64->ptr', sp], 0], 0],
                            ['let', [[p, i64, [xchg, i64, ['i64->ptr', sp], 0, 0]]], ['if', ['!=', p, 0], [ret, p]]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    'let',
                    [[m, i64, [sys, mmap, 0, 65536, 3, 34, -1, 0]]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                    [xadd, i64, ['i64->ptr', ['sym-addr', "acr_upb_stg_miss"]], 0, 1],
                    [ret, m]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_upb_stg_put",
            [[p, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', p, 0], [ret]],
            [
                'let',
                [
                    [n, i64, ['-', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_upb_stg_cap"]], 0], 1]],
                    [base, i64, ['sym-addr', "acr_upb_stg_slots"]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, n],
                    [
                        'let',
                        [[sp, i64, ['+', base, [shl, i, 3]]]],
                        [
                            'if',
                            ['==', ['load-acq', i64, ['i64->ptr', sp], 0], 0],
                            ['let-mv', [['_old', i64], [ok, b1]], [cas, i64, ['i64->ptr', sp], 0, 0, p], ['if', ok, [ret]]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                ['sys-void', munmap, p, 65536]
            ]
        ],
        [
            routine,
            "rt_acr_upb_stg_drain",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[base, i64, ['sym-addr', "acr_upb_stg_slots"]], [i, i64, 0]],
                [
                    while,
                    ['<', i, 128],
                    [
                        'let',
                        [[p, i64, [xchg, i64, ['i64->ptr', ['+', base, [shl, i, 3]]], 0, 0]]],
                        ['if', ['!=', p, 0], ['sys-void', munmap, p, 65536]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret]
            ]
        ],
        [
            routine,
            "rt_acr_upb_stg_cached",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[base, i64, ['sym-addr', "acr_upb_stg_slots"]], [i, i64, 0], [c, i64, 0]],
                [
                    while,
                    ['<', i, 128],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['+', base, [shl, i, 3]]], 0], 0],
                        ['set!', c, ['+', c, 1]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, c]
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
                                        [[b, i64, [call, "rt_acr_upb_begin_mode", fd, 2]]],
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
                                    [[rc, i64, [call, "rt_acr_upb_park", lk, w, 0]]],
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
                            [shl, ['and', th, 1048575], 6]
                        ]
                    ],
                    [stg, i64, ['if', ['!=', big, 0], [call, "rt_acr_upb_stg_get"], sbuf]]
                ],
                ['if', ['==', stg, 0], [tailcall, "rt_acr_upb_write_sync", th, fd, data, off0, tmo_ms]],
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
                    [[sbl, i64, [call, "rt_acr_upb_begin_mode", fd, 2]]],
                    [
                        'if',
                        ['==', ['and', sbl, 1], 0],
                        [
                            progn,
                            ['if', ['!=', sbl, 0], ['call-void', "rt_spin_unlock", sbl]],
                            ['if', ['!=', big, 0], ['call-void', "rt_acr_upb_stg_put", stg]],
                            [tailcall, "rt_acr_upb_write_sync", th, fd, data, off0, tmo_ms]
                        ]
                    ],
                    [xadd, i64, ['i64->ptr', tslot], 40, 1],
                    [
                        'let-mv',
                        [[off, i64], [status, i64]],
                        [call, "rt_acr_upb_send_loop", ['and', sbl, -2], th, fd, data, tmo_ms, stg, off0],
                        [xadd, i64, ['i64->ptr', tslot], 40, -1],
                        [
                            'if',
                            ['!=', big, 0],
                            [
                                'if',
                                ['==', status, 0],
                                ['call-void', "rt_acr_upb_stg_put", stg],
                                ['sys-void', munmap, stg, 65536]
                            ]
                        ],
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
                            [shl, ['and', th, 1048575], 6]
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
                        ['u>=', fd, 65536],
                        ['!=', [load, i64, ['i64->ptr', tslot], 24], 1]
                    ],
                    [ret, ['fix-word', -8]]
                ],
                [
                    'if',
                    [
                        'and',
                        ['>=', slen, 16384],
                        ['!=', ['and', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_p3_ok"]], 0], 4], 0]
                    ],
                    [tailcall, "rt_acr_zc_write", th, fd, data, tmo_ms]
                ],
                [
                    'if',
                    [
                        'or',
                        ['>', slen, 65536],
                        ['!=', ['and', on, 65536], 0],
                        ['!=', ['load-acq', i64, ['i64->ptr', tslot], 40], 0]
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

%% Emit ring-owned SEND_ZC slab accounting. The first 32 bytes are reactor-only metadata.
% local
xa_acr_upb_zc_cqe_routines() ->
    [
        [
            routine,
            "rt_acr_zc_publish",
            [[r, i64], [id, i64], [w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[p, i64, ['-', [load, i64, ['i64->ptr', w], 184], 32]]],
                [store, i64, ['i64->ptr', p], 0, [load, i64, ['i64->ptr', r], 4240]],
                [store, i64, ['i64->ptr', p], 8, id],
                [store, i64, ['i64->ptr', p], 16, 1],
                [store, i64, ['i64->ptr', p], 24, 0],
                [store, i64, ['i64->ptr', r], 4240, p],
                [store, i64, ['i64->ptr', r], 4248, ['+', [load, i64, ['i64->ptr', r], 4248], 1]],
                [store, i64, ['i64->ptr', w], 200, 1],
                ['call-void', "rt_acr_p3_stat", r, 48, 1],
                ['call-void', "rt_acr_p3_stat", r, 51, 1]
            ]
        ],
        [
            routine,
            "rt_acr_zc_cqe",
            [[r, i64], [id, i64], [res, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[link, i64, ['+', r, 4240]], [rc, i64, res]],
                [
                    while,
                    ['!=', [load, i64, ['i64->ptr', link], 0], 0],
                    [
                        'let*',
                        [[p, i64, [load, i64, ['i64->ptr', link], 0]], [refs, i64, [load, i64, ['i64->ptr', p], 16]]],
                        ['if', ['!=', [load, i64, ['i64->ptr', p], 8], id], [progn, ['set!', link, p], [continue]]],
                        [
                            'if',
                            ['!=', ['and', flags, 8], 0],
                            [
                                progn,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', [load, i64, ['i64->ptr', r], 4304], 0],
                                        ['==', [load, i64, ['i64->ptr', r], 4320], 2]
                                    ],
                                    [ret, res]
                                ],
                                ['call-void', "rt_acr_p3_stat", r, 49, 1],
                                ['if', ['!=', ['and', res, 2147483648], 0], ['call-void', "rt_acr_p3_stat", r, 50, 1]],
                                ['if', ['!=', [load, i64, ['i64->ptr', r], 4304], 0], ['call-void', "rt_acr_p3_stat", r, 55, 1]],
                                ['set!', refs, ['or', ['and', refs, 1], 4]]
                            ],
                            [
                                progn,
                                [
                                    'if',
                                    ['!=', [load, i64, ['i64->ptr', r], 4304], 0],
                                    [
                                        progn,
                                        ['if', ['!=', ['and', flags, 2], 0], ['call-void', "rt_acr_p3_stat", r, 56, 1]],
                                        ['if', ['and', ['==', res, -125], ['==', [load, i64, ['i64->ptr', p], 24], 1]], ['set!', rc, -1000]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['and', ['!=', ['and', flags, 2], 0], ['==', ['and', refs, 4], 0]],
                                    ['set!', refs, 2],
                                    ['set!', refs, 0]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', ['and', refs, 3], 0],
                            [store, i64, ['i64->ptr', p], 16, refs],
                            [
                                progn,
                                [store, i64, ['i64->ptr', link], 0, [load, i64, ['i64->ptr', p], 0]],
                                [store, i64, ['i64->ptr', r], 4248, ['-', [load, i64, ['i64->ptr', r], 4248], 1]],
                                ['call-void', "rt_acr_p3_stat", r, 51, -1],
                                ['call-void', "rt_acr_upb_stg_put", p]
                            ]
                        ],
                        [ret, rc]
                    ]
                ],
                [ret, rc]
            ]
        ],
        [
            routine,
            "rt_acr_zc_owned_p",
            [[r, i64], [id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[p, i64, [load, i64, ['i64->ptr', r], 4240]]],
                [
                    while,
                    ['!=', p, 0],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', p], 8], id],
                        [ret, ['and', [load, i64, ['i64->ptr', p], 16], 1]]
                    ],
                    ['set!', p, [load, i64, ['i64->ptr', p], 0]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_zc_abandon",
            [[r, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[n, i64, [load, i64, ['i64->ptr', r], 4248]]],
                ['if', ['!=', n, 0], ['call-void', "rt_acr_p3_stat", r, 52, n]]
            ]
        ]
    ].

%% Emit the TCP write path that stages a different slab for each SEND_ZC attempt.
% local
xa_acr_upb_zc_write_routines() ->
    [
        [
            routine,
            "rt_acr_zc_write",
            [[th, i64], [fd, i64], [data, val], [tmo, i64]],
            '->',
            [val],
            [
                'let',
                [
                    [total, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', data], 2]], 8]],
                    [off, i64, 0],
                    [deadline, i64, -1],
                    [dl, i64, 0],
                    [result, i64, -1],
                    [w, i64, ['ptr->i64', [alloca, 208]]],
                    [
                        tslot,
                        i64,
                        [
                            '+',
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                            [shl, ['and', th, 1048575], 6]
                        ]
                    ]
                ],
                [xadd, i64, ['i64->ptr', tslot], 40, 1],
                [
                    while,
                    ['<', off, total],
                    [
                        'if',
                        ['>', tmo, 0],
                        [
                            'let-mv',
                            [[next, i64], [wdl, i64]],
                            [call, "rt_acr_net_wait_dl", deadline, tmo],
                            ['set!', deadline, next],
                            ['set!', dl, wdl]
                        ]
                    ],
                    ['if', ['<', dl, 0], [break]],
                    [
                        'let*',
                        [
                            [n, i64, ['if', ['>', ['-', total, off], 65504], 65504, ['-', total, off]]],
                            [p, i64, ['if', ['<', n, 16384], 0, [call, "rt_acr_upb_stg_get"]]],
                            [rc, i64, -1000]
                        ],
                        [
                            'if',
                            ['!=', p, 0],
                            [
                                progn,
                                [
                                    memcpy,
                                    ['i64->ptr', ['+', p, 32]],
                                    ['i64->ptr', ['+', ['+', ['-', ['val->i64', data], 2], 16], off]],
                                    n
                                ],
                                [
                                    'let',
                                    [[sb, i64, [call, "rt_acr_upb_begin_mode", fd, 2]]],
                                    [
                                        'if',
                                        ['!=', sb, 0],
                                        [
                                            'if',
                                            ['and', ['!=', ['and', sb, 1], 0], ['<', [call, "rt_acr_zc_pressure", ['and', sb, -2]], 128]],
                                            [
                                                progn,
                                                ['call-void', "rt_acr_upb_fill", w, fd, th, 47, 0, dl],
                                                [store, i64, ['i64->ptr', w], 184, ['+', p, 32]],
                                                [store, i64, ['i64->ptr', w], 192, n],
                                                [store, i64, ['i64->ptr', w], 200, 0],
                                                ['set!', rc, [call, "rt_acr_upb_park", ['and', sb, -2], w, 3]],
                                                ['if', ['!=', [load, i64, ['i64->ptr', w], 200], 0], ['set!', p, 0]]
                                            ],
                                            ['call-void', "rt_spin_unlock", ['and', sb, -2]]
                                        ]
                                    ]
                                ],
                                ['call-void', "rt_acr_upb_stg_put", p]
                            ]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['==', rc, -1000],
                                ['==', rc, -11],
                                ['==', rc, -12],
                                ['==', rc, -22],
                                ['==', rc, -95],
                                ['==', rc, -105]
                            ],
                            [progn, ['set!', result, [call, "rt_acr_zc_sync", th, fd, data, off, deadline]], [break]]
                        ],
                        ['if', ['or', ['<=', rc, 0], ['>', rc, n]], [break]],
                        ['set!', off, ['+', off, rc]]
                    ]
                ],
                [xadd, i64, ['i64->ptr', tslot], 40, -1],
                ['call-void', "rt_acr_tcp_fd_put", th],
                ['if', ['==', off, total], ['set!', result, off]],
                [ret, ['if', ['>=', result, 0], ['fix-word', [shl, result, 3]], [nil]]]
            ]
        ],
        [
            routine,
            "rt_acr_zc_pressure",
            [[sb, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[r, i64, [load, i64, ['i64->ptr', sb], 48]]],
                [ret, ['+', [load, i64, ['i64->ptr', r], 4248], [load, i64, ['i64->ptr', r], 368]]]
            ]
        ],
        [
            routine,
            "rt_acr_zc_sync",
            [[th, i64], [fd, i64], [data, val], [off, i64], [deadline, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', deadline, 0], [tailcall, "rt_acr_upb_send_sync", th, fd, data, off, -1]],
            [
                'let',
                [[now, i64, [call, "rt_acr_now_ns"]]],
                ['if', ['or', ['<', now, 0], ['>=', now, deadline]], [ret, -1]],
                [
                    tailcall,
                    "rt_acr_upb_send_sync",
                    th,
                    fd,
                    data,
                    off,
                    [sdiv, ['+', ['-', deadline, now], 999999], 1000000]
                ]
            ]
        ]
    ].

%% Emit UDP socket records and cancellation transitions under the shard lock.
% local
xa_acr_upb_udp_state_routines() ->
    [
        [
            routine,
            "rt_acr_udp_state",
            [[r, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[idx, i64, [load, i64, ['i64->ptr', r], 4272]]],
                [
                    ret,
                    [
                        'if',
                        ['or', ['==', idx, 0], ['u>=', fd, 65536]],
                        0,
                        [load, i64, ['i64->ptr', ['+', idx, [shl, fd, 3]]], 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_new",
            [[r, i64], [fd, i64], [th, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>=', fd, 65536], [ret, 0]],
            [
                'let',
                [[idx, i64, [load, i64, ['i64->ptr', r], 4272]]],
                [
                    'if',
                    ['==', idx, 0],
                    [
                        progn,
                        ['set!', idx, [sys, mmap, 0, 524288, 3, 34, -1, 0]],
                        ['if', ['<=', idx, 0], [ret, 0]],
                        [store, i64, ['i64->ptr', r], 4272, idx]
                    ]
                ],
                [
                    'let',
                    [[a, i64, [sys, mmap, 0, 4460544, 3, 34, -1, 0]], [first, i64, [load, i64, ['i64->ptr', r], 4256]]],
                    ['if', ['<=', a, 0], [ret, 0]],
                    [
                        'let',
                        [[m, i64, [sys, mmap, 0, 4096, 3, 34, -1, 0]]],
                        ['if', ['<=', m, 0], [progn, ['call-void', "rt_acr_udp_free_fifo", a], [ret, 0]]],
                        [store, i32, ['i64->ptr', m], 8, [trunc, i32, 28]],
                        [store, i64, ['i64->ptr', a], 64, m]
                    ],
                    [store, i64, ['i64->ptr', a], 0, first],
                    ['if', ['!=', first, 0], [store, i64, ['i64->ptr', first], 8, a]],
                    [store, i64, ['i64->ptr', a], 16, fd],
                    [store, i64, ['i64->ptr', a], 56, th],
                    [store, i64, ['i64->ptr', r], 4256, a],
                    [store, i64, ['i64->ptr', ['+', idx, [shl, fd, 3]]], 0, a],
                    [ret, a]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_unlink",
            [[r, i64], [a, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[next, i64, [load, i64, ['i64->ptr', a], 0]], [prev, i64, [load, i64, ['i64->ptr', a], 8]]],
                [
                    'if',
                    ['==', prev, 0],
                    [store, i64, ['i64->ptr', r], 4256, next],
                    [store, i64, ['i64->ptr', prev], 0, next]
                ],
                ['if', ['!=', next, 0], [store, i64, ['i64->ptr', next], 8, prev]]
            ]
        ],
        [
            routine,
            "rt_acr_udp_drop",
            [[r, i64], [a, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_acr_udp_unlink", r, a],
            ['call-void', "rt_acr_udp_release_msg", a],
            ['call-void', "rt_acr_udp_free_fifo", a]
        ],
        [
            routine,
            "rt_acr_udp_free_fifo",
            [[a, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['sys-void', munmap, a, 4460544]
        ],
        [
            routine,
            "rt_acr_udp_release_msg",
            [[a, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['==', ['and', [load, i64, ['i64->ptr', a], 32], 1], 0],
                ['sys-void', munmap, [load, i64, ['i64->ptr', a], 64], 4096]
            ]
        ],
        [
            routine,
            "rt_acr_udp_cancel",
            [[sb, i64], [r, i64], [a, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[id, i64, [load, i64, ['i64->ptr', a], 24]], [f, i64, [load, i64, ['i64->ptr', a], 32]]],
                ['if', ['or', ['==', id, 0], ['!=', ['and', f, 2], 0]], [ret, 0]],
                ['if', ['==', ['and', f, 1], 0], [progn, [store, i64, ['i64->ptr', a], 24, 0], [ret, 0]]],
                [
                    'if',
                    ['==', [call, "rt_acr_uring_cancel_token_locked", r, id], 0],
                    [progn, ['call-void', "rt_acr_uring_kick", sb], [ret, 2]]
                ],
                [store, i64, ['i64->ptr', a], 32, ['or', f, 2]],
                [store, i64, ['i64->ptr', r], 208, ['+', [load, i64, ['i64->ptr', r], 208], 1]],
                ['if', ['!=', [call, "rt_acr_uring_local_p", sb], 0], [ret, 1]],
                [store, i64, ['i64->ptr', r], 248, ['+', [load, i64, ['i64->ptr', r], 248], 1]],
                ['call-void', "rt_acr_uring_kick", sb],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_udp_forget",
            [[sb, i64], [r, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[a, i64, [call, "rt_acr_udp_state", r, fd]]],
                ['if', ['==', a, 0], [ret, 0]],
                [store, i64, ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 4272], [shl, fd, 3]]], 0, 0],
                [store, i64, ['i64->ptr', a], 32, ['or', [load, i64, ['i64->ptr', a], 32], 4]],
                [
                    'let',
                    [[q, i64, [call, "rt_acr_udp_cancel", sb, r, a]]],
                    ['if', ['==', [load, i64, ['i64->ptr', a], 24], 0], ['call-void', "rt_acr_udp_drop", r, a]],
                    [ret, q]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_wait_cancelled",
            [[sb, i64], [fd, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[r, i64, [load, i64, ['i64->ptr', sb], 48]]],
                ['if', ['==', r, 0], [ret]],
                [
                    'let',
                    [[a, i64, [call, "rt_acr_udp_state", r, fd]]],
                    [
                        'if',
                        ['and', ['!=', a, 0], ['==', [call, "rt_acr_upb_accept_has_waiter", fd, 8], 0]],
                        [call, "rt_acr_udp_cancel", sb, r, a]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_stage",
            [[r, i64], [id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[fd, i64, ['-', ['and', id, 131071], 1]], [a, i64, [call, "rt_acr_udp_state", r, fd]]],
                ['if', ['or', ['==', a, 0], ['!=', [load, i64, ['i64->ptr', a], 24], id]], [ret, 1]],
                [
                    'if',
                    ['==', [call, "rt_acr_udp_ring_setup", r], 0],
                    [
                        progn,
                        [store, i64, ['i64->ptr', a], 32, 8],
                        [ret, ['if', ['==', [call, "rt_acr_uring_put_locked", r, 0, -1, 0, id], 0], 0, 1]]
                    ]
                ],
                ['if', ['==', [call, "rt_acr_udp_sqe", r, fd, [load, i64, ['i64->ptr', a], 64], id], 0], [ret, 0]],
                [store, i64, ['i64->ptr', a], 32, 1],
                [store, i64, ['i64->ptr', r], 4264, ['+', [load, i64, ['i64->ptr', r], 4264], 1]],
                [store, i64, ['i64->ptr', r], 192, ['+', [load, i64, ['i64->ptr', r], 192], 1]],
                ['call-void', "rt_acr_p3_stat", r, 43, 1],
                ['call-void', "rt_acr_p3_stat", r, 46, 1],
                [ret, 1]
            ]
        ]
    ].

%% Emit UDP completion handlers that validate bounds and preserve whole datagrams in FIFO order.
% local
xa_acr_upb_udp_cqe_routines() ->
    [
        [
            routine,
            "rt_acr_udp_stash",
            [[sb, i64], [r, i64], [a, i64], [src, ptr], [res, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', res, 44], ['>', res, 69632]], [ret, 0]],
            [
                'let*',
                [
                    [name, i64, [zext, i64, [load, i32, src, 0]]],
                    [control, i64, [zext, i64, [load, i32, src, 4]]],
                    [payload, i64, [zext, i64, [load, i32, src, 8]]],
                    [flags, i64, [zext, i64, [load, i32, src, 12]]],
                    [family, i64, [zext, i64, [load, i16, src, 16]]],
                    [tail, i64, [load, i64, ['i64->ptr', a], 48]]
                ],
                [
                    'if',
                    [
                        'or',
                        [
                            'and',
                            ['not', ['and', ['==', name, 16], ['==', family, 2]]],
                            ['not', ['and', ['==', name, 28], ['==', family, 10]]]
                        ],
                        ['!=', control, 0],
                        ['!=', ['and', flags, 40], 0],
                        ['>', payload, ['-', res, 44]]
                    ],
                    [ret, 0]
                ],
                ['call-void', "rt_acr_udp_mark", sb, r, a],
                [
                    'let',
                    [[w, i64, [load, i64, ['i64->ptr', a], 80]]],
                    [
                        'if',
                        ['!=', w, 0],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', w], 176]]],
                            [
                                'if',
                                ['<', n, [load, i64, ['i64->ptr', w], 192]],
                                [
                                    progn,
                                    [
                                        'call-void',
                                        "rt_acr_udp_copy_msg",
                                        src,
                                        ['i64->ptr', ['+', [load, i64, ['i64->ptr', w], 184], [shl, n, 6]]],
                                        [load, i64, ['i64->ptr', w], 168]
                                    ],
                                    [store, i64, ['i64->ptr', w], 176, ['+', n, 1]],
                                    [ret, 1]
                                ]
                            ]
                        ]
                    ]
                ],
                ['if', ['>=', ['-', tail, [load, i64, ['i64->ptr', a], 40]], 64], [ret, 0]],
                [
                    'let*',
                    [
                        [off, i64, ['*', ['and', tail, 63], 69632]],
                        [bytes, i64, ['+', 44, payload]],
                        [hi, i64, ['+', off, bytes]]
                    ],
                    [memcpy, ['i64->ptr', ['+', ['+', a, 4096], off]], src, bytes],
                    ['if', ['>', hi, [load, i64, ['i64->ptr', a], 88]], [store, i64, ['i64->ptr', a], 88, hi]]
                ],
                [store, i64, ['i64->ptr', a], 48, ['+', tail, 1]],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_udp_cqe_record",
            [[r, i64], [fd, i64], [id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[a, i64, [call, "rt_acr_udp_state", r, fd]]],
                ['if', ['and', ['!=', a, 0], ['==', [load, i64, ['i64->ptr', a], 24], id]], [ret, a]],
                ['set!', a, [load, i64, ['i64->ptr', r], 4256]],
                [
                    while,
                    ['!=', a, 0],
                    ['if', ['==', [load, i64, ['i64->ptr', a], 24], id], [ret, a]],
                    ['set!', a, [load, i64, ['i64->ptr', a], 0]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_udp_mark",
            [[sb, i64], [r, i64], [a, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['!=', [load, i64, ['i64->ptr', a], 72], 0], [ret]],
            [store, i64, ['i64->ptr', a], 72, ['or', [load, i64, ['i64->ptr', r], 4328], 1]],
            [store, i64, ['i64->ptr', r], 4328, a],
            ['if', ['!=', [load, i64, ['i64->ptr', a], 40], [load, i64, ['i64->ptr', a], 48]], [ret]],
            [
                'let-mv',
                [[first, i64], [noff, i64]],
                [call, "rt_acr_reactor_fd_iter", ['+', sb, 24], [load, i64, ['i64->ptr', a], 16]],
                [
                    'let',
                    [[w, i64, first]],
                    [
                        while,
                        ['!=', w, 0],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', w], 112], 8],
                            [progn, [store, i64, ['i64->ptr', a], 80, w], [ret]]
                        ],
                        ['set!', w, [load, i64, ['i64->ptr', ['+', w, noff]], 0]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_flush",
            [[sb, i64], [r, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[a, i64, [load, i64, ['i64->ptr', r], 4328]], [wake, i64, wake0]],
                [store, i64, ['i64->ptr', r], 4328, 0],
                [
                    while,
                    ['!=', a, 0],
                    [
                        'let',
                        [
                            [next, i64, ['and', [load, i64, ['i64->ptr', a], 72], -2]],
                            [w, i64, [load, i64, ['i64->ptr', a], 80]]
                        ],
                        [store, i64, ['i64->ptr', a], 72, 0],
                        [store, i64, ['i64->ptr', a], 80, 0],
                        [
                            'if',
                            ['and', ['!=', w, 0], ['>', [load, i64, ['i64->ptr', w], 176], 0]],
                            [
                                progn,
                                ['call-void', "rt_acr_reactor_unlink_locked", ['+', sb, 24], w],
                                [store, i64, ['i64->ptr', w], 48, 1],
                                [store, i64, ['i64->ptr', w], 0, wake],
                                ['set!', wake, w]
                            ]
                        ],
                        [
                            'let',
                            [[queued, i64, ['-', [load, i64, ['i64->ptr', a], 48], [load, i64, ['i64->ptr', a], 40]]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['>', queued, 0],
                                    ['==', [load, i64, ['i64->ptr', r], 4304], 0],
                                    ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0]
                                ],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', a], 32, ['or', [load, i64, ['i64->ptr', a], 32], 16]],
                                    [call, "rt_acr_udp_cancel", sb, r, a]
                                ]
                            ],
                            [
                                'if',
                                ['or', ['>', queued, 0], ['==', [load, i64, ['i64->ptr', a], 24], 0]],
                                ['set!', wake, [call, "rt_acr_udp_wake", sb, [load, i64, ['i64->ptr', a], 16], wake]]
                            ]
                        ],
                        ['set!', a, next]
                    ]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_udp_wake",
            [[sb, i64], [fd, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[first, i64], [noff, i64]],
                [call, "rt_acr_reactor_fd_iter", ['+', sb, 24], fd],
                [
                    'let',
                    [[w, i64, first], [wake, i64, wake0]],
                    [
                        while,
                        ['!=', w, 0],
                        [
                            'let',
                            [[next, i64, [load, i64, ['i64->ptr', ['+', w, noff]], 0]]],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', w], 112], 8],
                                [
                                    progn,
                                    ['call-void', "rt_acr_reactor_unlink_locked", ['+', sb, 24], w],
                                    [store, i64, ['i64->ptr', w], 48, 1],
                                    [store, i64, ['i64->ptr', w], 0, wake],
                                    ['set!', wake, w]
                                ]
                            ],
                            ['set!', w, next]
                        ]
                    ],
                    [ret, wake]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_cqe",
            [[sb, i64], [r, i64], [id, i64], [res, i64], [flags, i64], [wake, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [fd, i64, ['-', ['and', id, 131071], 1]],
                    [a, i64, [call, "rt_acr_udp_cqe_record", r, fd, id]],
                    [f, i64, ['if', ['==', a, 0], 0, [load, i64, ['i64->ptr', a], 32]]],
                    [bid, i64, [shr, flags, 16]]
                ],
                [
                    'if',
                    ['and', ['!=', ['and', flags, 1], 0], ['u<', bid, 256], ['!=', res, -105]],
                    [
                        progn,
                        ['call-void', "rt_acr_p3_stat", r, 47, 1],
                        [
                            'if',
                            ['and', ['!=', a, 0], ['==', ['and', f, 4], 0]],
                            [
                                'let*',
                                [
                                    [src, ptr, ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 4288], ['*', bid, 69632]]]],
                                    [taken, i64, [call, "rt_acr_udp_stash", sb, r, a, src, res]]
                                ],
                                ['call-void', "rt_acr_p3_stat", r, ['if', ['==', taken, 0], 45, 44], 1]
                            ]
                        ],
                        ['call-void', "rt_acr_udp_recycle", r, bid],
                        ['call-void', "rt_acr_p3_stat", r, 47, -1]
                    ]
                ],
                ['if', ['==', a, 0], [ret, wake]],
                [
                    'if',
                    ['!=', ['and', flags, 2], 0],
                    [store, i64, ['i64->ptr', r], 200, ['+', [load, i64, ['i64->ptr', r], 200], 1]]
                ],
                [
                    'if',
                    ['==', ['and', flags, 2], 0],
                    [
                        progn,
                        [store, i64, ['i64->ptr', a], 24, 0],
                        [
                            'if',
                            ['!=', ['and', f, 1], 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', r], 4264, ['-', [load, i64, ['i64->ptr', r], 4264], 1]],
                                ['call-void', "rt_acr_p3_stat", r, 46, -1]
                            ]
                        ],
                        [
                            store,
                            i64,
                            ['i64->ptr', a],
                            32,
                            ['or', ['and', f, 28], ['if', ['and', ['<', res, 0], ['!=', res, -105], ['!=', res, -125]], 8, 0]]
                        ],
                        [
                            'if',
                            ['!=', ['and', f, 4], 0],
                            [
                                progn,
                                ['if', ['==', [load, i64, ['i64->ptr', r], 4304], 0], ['call-void', "rt_acr_udp_drop", r, a]],
                                [ret, wake]
                            ]
                        ],
                        ['call-void', "rt_acr_udp_mark", sb, r, a]
                    ]
                ],
                [ret, wake]
            ]
        ]
    ].

%% Emit the UDP FIFO transfer to a live handle and safe stalled-owner fallback.
% local
xa_acr_upb_udp_spill_routines() ->
    [
        [
            routine,
            "rt_acr_udp_spill_all",
            [[r, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[a, i64, [load, i64, ['i64->ptr', r], 4256]]],
                [
                    while,
                    ['!=', a, 0],
                    [
                        'let',
                        [[next, i64, [load, i64, ['i64->ptr', a], 0]]],
                        [
                            'if',
                            [
                                'and',
                                ['==', ['and', [load, i64, ['i64->ptr', a], 32], 4], 0],
                                ['!=', [load, i64, ['i64->ptr', a], 40], [load, i64, ['i64->ptr', a], 48]]
                            ],
                            [
                                'let*',
                                [[th, i64, [load, i64, ['i64->ptr', a], 56]], [lk, i64, [call, "rt_acr_tcp_fd_lock_ptr", th]]],
                                ['call-void', "rt_spin_lock", lk],
                                [
                                    'let',
                                    [[ep, i64, [call, "rt_acr_tcp_fd_slot_locked", th]]],
                                    [
                                        'if',
                                        ['and', ['!=', ep, 0], ['==', [load, i64, ['i64->ptr', ep], 24], 2]],
                                        [
                                            progn,
                                            ['call-void', "rt_acr_udp_unlink", r, a],
                                            ['call-void', "rt_acr_udp_release_msg", a],
                                            [store, i64, ['i64->ptr', a], 64, 0],
                                            [
                                                store,
                                                i64,
                                                ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 4272], [shl, [load, i64, ['i64->ptr', a], 16], 3]]],
                                                0,
                                                0
                                            ],
                                            ['store-rel', i64, ['i64->ptr', ep], 32, a],
                                            ['store-rel', i64, ['i64->ptr', ep], 16, 1]
                                        ]
                                    ]
                                ],
                                ['call-void', "rt_spin_unlock", lk]
                            ]
                        ],
                        ['set!', a, next]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_peer_p",
            [[r, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[a, i64, [call, "rt_acr_udp_state", r, fd]]],
                [
                    'if',
                    [
                        'or',
                        ['==', a, 0],
                        ['!=', ['and', [load, i64, ['i64->ptr', a], 32], 1], 0],
                        ['!=', [load, i64, ['i64->ptr', a], 40], [load, i64, ['i64->ptr', a], 48]]
                    ],
                    [ret, 0]
                ],
                [
                    'let',
                    [[w, i64, [load, i64, ['i64->ptr', [call, "rt_acr_reactor_fdwt_ptr", fd]], 0]], [n, i64, 0]],
                    [
                        while,
                        ['!=', w, 0],
                        ['if', ['==', [load, i64, ['i64->ptr', w], 112], 8], ['set!', n, ['+', n, 1]]],
                        ['if', ['>', n, 1], [ret, 0]],
                        ['set!', w, [load, i64, ['i64->ptr', w], 120]]
                    ],
                    [ret, ['if', ['==', n, 1], 1, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_peer_fallback",
            [[sb, i64], [r, i64], [fd, i64], [th, i64]],
            '->',
            nil,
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
                            [shl, ['and', th, 1048575], 6]
                        ]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', ep], 16, 1],
                [call, "rt_acr_udp_forget", sb, r, fd]
            ]
        ]
    ].

%% Return every completion I/O Alien-S v2 form, appended to the reactor's form list.
xa_acr_upb_routines() ->
    xa_acr_reactor_concat(
        [
            xa_acr_upb_data_forms(),
            xa_acr_upb_ring_routines(),
            xa_acr_upb_accept_probe_routines(),
            xa_acr_upb_accept_table_routines(),
            xa_acr_upb_accept_cqe_routines(),
            xa_acr_upb_accept_actor_routines(),
            xa_acr_upb_accept_close_routines(),
            xa_acr_upb_stash_routines(),
            xa_acr_upb_cqe_routines(),
            xa_acr_upb_cancel_routines(),
            xa_acr_upb_begin_routines(),
            xa_acr_upb_op_routines(),
            xa_acr_upb_read_routines(),
            xa_acr_upb_spill_routines(),
            xa_acr_upb_splice_routines(),
            xa_acr_upb_stg_routines(),
            xa_acr_upb_send_routines(),
            xa_acr_upb_zc_cqe_routines(),
            xa_acr_upb_zc_write_routines(),
            xa_acr_upb_udp_state_routines(),
            xa_acr_upb_udp_cqe_routines(),
            xa_acr_upb_udp_spill_routines()
        ]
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
        ["rt_acr_upb_accept_probe", nil, ["i64"]],
        ["rt_acr_upb_accept_probe_connect", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_probe_drain", ["i64"], ["i64"]],
        ["rt_acr_upb_accept_state", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_new_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_pop_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_push_locked", ["i64", "i64", "i64"], nil],
        ["rt_acr_upb_accept_detach_locked", ["i64", "i64"], nil],
        ["rt_acr_upb_accept_clear_locked", ["i64", "i64"], nil],
        ["rt_acr_upb_accept_drop_locked", ["i64", "i64", "i64"], nil],
        ["rt_acr_upb_accept_release", ["i64"], nil],
        ["rt_acr_upb_accept_arm_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_sqe_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_disarm_locked", ["i64", "i64", "i64"], nil],
        ["rt_acr_upb_accept_has_waiter", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_idle_locked", ["i64", "i64"], nil],
        ["rt_acr_upb_accept_deliver_locked", ["i64", "i64", "i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_upb_accept_offer_locked", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_cqe_locked", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_stat_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_kind", ["i64"], ["i64"]],
        ["rt_acr_upb_accept_ring_locked", ["i64"], ["i64"]],
        ["rt_acr_upb_accept", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_resume_locked", ["i64", "i64", "i64"], nil],
        ["rt_acr_upb_accept_wait_locked", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_result", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_saved", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_close", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_await", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_retire_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_save_locked", ["i64", "i64", "i64"], nil],
        ["rt_acr_upb_accept_retire_cancel_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_accept_drain_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_sqe_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_put_sqe", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_put_zc_sqe", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_push_locked", ["i64", "i64", "i64", "i64"], nil],
        ["rt_acr_upb_take_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_forget_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_dirty_mark_locked", ["i64", "i64"], nil],
        ["rt_acr_upb_ms_cqe_locked", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_deliver_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_flush_dirty_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_find_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_cqe_locked", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_cancel_locked", ["i64", "i64", "i64"], nil],
        ["rt_acr_upb_retire_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_test_stat", ["i64"], ["i64"]],
        ["rt_acr_upb_begin", ["i64"], ["i64"]],
        ["rt_acr_upb_begin_mode", ["i64", "i64"], ["i64"]],
        ["rt_acr_upb_park", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_park_wk", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_token_locked", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_stream_p", ["i64"], ["i64"]],
        ["rt_acr_upb_fill", ["i64", "i64", "i64", "i64", "i64", "i64"], nil],
        ["rt_acr_upb_unlock_wake", ["i64", "i64"], nil],
        ["rt_acr_upb_recv_locked", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_ring_read", ["i64", "i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_read_result", ["i64", "i64", "i64"], ["val"]],
        ["rt_acr_upb_read_staged", ["i64", "i64", "i64", "i64", "i64"], ["val"]],
        ["rt_acr_upb_read_large", ["i64", "i64", "i64", "i64"], ["val"]],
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
        ["rt_acr_upb_stg_get", nil, ["i64"]],
        ["rt_acr_upb_stg_put", ["i64"], nil],
        ["rt_acr_upb_stg_drain", nil, nil],
        ["rt_acr_upb_stg_cached", nil, ["i64"]],
        ["rt_acr_upb_send_loop", ["i64", "i64", "i64", "val", "i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_upb_send_sync", ["i64", "i64", "val", "i64", "i64"], ["i64"]],
        ["rt_acr_upb_write_sync", ["i64", "i64", "val", "i64", "i64"], ["val"]],
        ["rt_acr_upb_write_ops", ["i64", "i64", "val", "i64", "i64"], ["val"]],
        ["rt_acr_upb_write", ["i64", "i64", "val", "i64"], ["val"]],
        ["rt_acr_zc_publish", ["i64", "i64", "i64"], nil],
        ["rt_acr_zc_cqe", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_zc_owned_p", ["i64", "i64"], ["i64"]],
        ["rt_acr_zc_abandon", ["i64"], nil],
        ["rt_acr_zc_write", ["i64", "i64", "val", "i64"], ["val"]],
        ["rt_acr_zc_pressure", ["i64"], ["i64"]],
        ["rt_acr_zc_sync", ["i64", "i64", "val", "i64", "i64"], ["i64"]],
        ["rt_acr_udp_state", ["i64", "i64"], ["i64"]],
        ["rt_acr_udp_new", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_udp_unlink", ["i64", "i64"], nil],
        ["rt_acr_udp_drop", ["i64", "i64"], nil],
        ["rt_acr_udp_free_fifo", ["i64"], nil],
        ["rt_acr_udp_release_msg", ["i64"], nil],
        ["rt_acr_udp_cancel", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_udp_forget", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_udp_wait_cancelled", ["i64", "i64"], nil],
        ["rt_acr_udp_stage", ["i64", "i64"], ["i64"]],
        ["rt_acr_udp_stash", ["i64", "i64", "i64", "ptr", "i64"], ["i64"]],
        ["rt_acr_udp_mark", ["i64", "i64", "i64"], nil],
        ["rt_acr_udp_flush", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_udp_cqe_record", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_udp_wake", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_udp_cqe", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_udp_spill_all", ["i64"], nil],
        ["rt_acr_udp_peer_p", ["i64", "i64"], ["i64"]],
        ["rt_acr_udp_peer_fallback", ["i64", "i64", "i64", "i64"], nil]
    ].

%% Prepend n zero quads to the reversed data IR acc (the staging slab pool slots).
% local
xa_acr_upb_zero_quads(Acc, N) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_acr_upb_zero_quads(xa_asm(Acc, quad_data(0)), al_wrap((N - 1)))
    end.

%% Return the trailing uring-only .data IR: the issuer-rejection counter, the requested buffer count, and the
%% staging slab pool (slot count + 1, map count, 128 slots). Emitters place it after all other data so no epoll
%% offset moves.
xa_acr_upb_uring_data_ir() ->
    lists:reverse(xa_acr_upb_zero_quads(
    xa_asm(
        nil,
        label("acr_uring_eexist"),
        quad_data(0),
        label("acr_uring_pbuf_on"),
        quad_data(0),
        label("acr_uring_batch_on"),
        quad_data(0),
        label("acr_uring_accept_ok"),
        quad_data(0),
        label("acr_upb_stg_cap"),
        quad_data(0),
        label("acr_upb_stg_miss"),
        quad_data(0),
        label("acr_uring_p3_ok"),
        quad_data(0),
        label("acr_uring_p3_stats"),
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
        label("acr_upb_stg_slots")
    ),
    128
)).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

