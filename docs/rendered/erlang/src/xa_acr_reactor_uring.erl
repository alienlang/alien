% [Alien pure view (erlang) | 18 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_p3_probe_routines/0, xa_acr_udp_ring_routines/0, xa_acr_udp_probe_routines/0, xa_acr_p3_retire_routines/0, xa_acr_reactor_uring_routines/0, xa_acr_reactor_close_routines/0]).

%% Emit the Phase 3 feature probe and counters. Masks 2 and 4 are active capabilities.
xa_acr_p3_probe_routines() ->
    [
        [
            routine,
            "rt_acr_p3_stat",
            [[r, i64], [which, i64], [delta, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[p, ptr, ['i64->ptr', ['+', ['+', r, 4352], [shl, ['-', which, 43], 3]]]]],
                [store, i64, p, 0, ['+', [load, i64, p, 0], delta]]
            ]
        ],
        [
            routine,
            "rt_acr_p3_stat_retire",
            [[r, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[i, i64, 0], [base, i64, ['sym-addr', "acr_uring_p3_stats"]]],
                [
                    while,
                    ['<', i, 14],
                    [
                        'let',
                        [[n, i64, [load, i64, ['i64->ptr', ['+', r, 4352]], [shl, i, 3]]]],
                        ['if', ['!=', n, 0], [xadd, i64, ['i64->ptr', base], [shl, i, 3], n]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_p3_stat_read",
            [[which, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_p3_ok"]], 0], 0], [ret, 0]],
            [
                'let*',
                [
                    [off, i64, [shl, ['-', which, 43], 3]],
                    [p, i64, ['+', ['sym-addr', "acr_uring_p3_stats"], off]],
                    [ws, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]],
                    [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let*',
                        [[retired, i64, ['load-acq', i64, ['i64->ptr', p], 0]], [n, i64, retired], [i, i64, 0]],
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
                                    ['if', ['!=', r, 0], ['set!', n, ['+', n, [load, i64, ['i64->ptr', ['+', r, 4352]], off]]]]
                                ],
                                ['call-void', "rt_spin_unlock", sb]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        ['if', ['==', retired, ['load-acq', i64, ['i64->ptr', p], 0]], [ret, n]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_p3_probe",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [apple, [ret, 0]],
                [android, [ret, 0]],
                ['acr-lib', [ret, 0]],
                [
                    portable,
                    [
                        'let*',
                        [
                            [
                                zc,
                                i64,
                                [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring_send_zc"]], 24, 0, 0, 1]
                            ],
                            [
                                udp,
                                i64,
                                [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring_udp_mshot"]], 26, 0, 0, 1]
                            ]
                        ],
                        ['if', ['==', ['or', zc, udp], 0], [ret, 0]],
                        [tailcall, "rt_acr_p3_probe_requested", zc, udp]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_p3_probe_requested",
            [[zc, i64], [udp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [r, i64, [call, "rt_acr_uring_open", 1, 12800]],
                    [probe, i64, ['ptr->i64', [alloca, 400]]],
                    [bits, i64, 0]
                ],
                ['if', ['==', r, 0], [ret, 0]],
                [memset, ['i64->ptr', probe], 0, 400],
                [
                    'if',
                    ['>=', [call, "rt_acr_sys_io_uring_register", [load, i64, ['i64->ptr', r], 0], 8, probe, 48], 0],
                    [
                        progn,
                        [
                            'if',
                            ['and', ['!=', zc, 0], ['!=', ['and', [zext, i64, [load, i16, ['i64->ptr', probe], 394]], 1], 0]],
                            ['set!', bits, 4]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['!=', udp, 0],
                                ['!=', ['and', [zext, i64, [load, i16, ['i64->ptr', probe], 98]], 1], 0],
                                ['!=', [call, "rt_acr_uring_enable_locked", r], 0],
                                ['!=', [call, "rt_acr_udp_probe", r], 0]
                            ],
                            ['set!', bits, ['or', bits, 2]]
                        ]
                    ]
                ],
                ['call-void', "rt_acr_uring_dispose", r],
                [ret, bits]
            ]
        ]
    ].

%% Emit the UDP provided-buffer group, separate from the TCP group's 4 KiB buffers.
xa_acr_udp_ring_routines() ->
    [
        [
            routine,
            "rt_acr_udp_ring_setup",
            [[r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[old, i64, [load, i64, ['i64->ptr', r], 4280]]],
                ['if', ['!=', old, 0], [ret, ['if', ['<', old, 0], 0, 1]]]
            ],
            [store, i64, ['i64->ptr', r], 4280, -1],
            [
                'let',
                [[br, i64, [sys, mmap, 0, 4096, 3, 34, -1, 0]]],
                ['if', ['<=', br, 0], [ret, 0]],
                [
                    'let',
                    [[base, i64, [sys, mmap, 0, 17825792, 3, 34, -1, 0]], [reg, ptr, [alloca, 40]], [i, i64, 0]],
                    ['if', ['<=', base, 0], [progn, ['sys-void', munmap, br, 4096], [ret, 0]]],
                    [
                        while,
                        ['<', i, 256],
                        [
                            'let',
                            [[p, ptr, ['i64->ptr', ['+', br, [shl, i, 4]]]]],
                            [store, i64, p, 0, ['+', base, ['*', i, 69632]]],
                            [store, i32, p, 8, [trunc, i32, 69632]],
                            [store, i16, p, 12, [trunc, i16, i]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    ['store-rel', i16, ['i64->ptr', br], 14, [trunc, i16, 256]],
                    [memset, reg, 0, 40],
                    [store, i64, reg, 0, br],
                    [store, i32, reg, 8, [trunc, i32, 256]],
                    [store, i16, reg, 12, [trunc, i16, 2]],
                    [
                        'if',
                        [
                            '<',
                            [call, "rt_acr_sys_io_uring_register", [load, i64, ['i64->ptr', r], 0], 22, ['ptr->i64', reg], 1],
                            0
                        ],
                        [progn, ['sys-void', munmap, base, 17825792], ['sys-void', munmap, br, 4096], [ret, 0]]
                    ],
                    [store, i64, ['i64->ptr', r], 4288, base],
                    [store, i64, ['i64->ptr', r], 4296, 256],
                    [store, i64, ['i64->ptr', r], 4280, br],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_recycle",
            [[r, i64], [bid, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [br, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 4280]]],
                    [tail, i64, [load, i64, ['i64->ptr', r], 4296]],
                    [p, ptr, ['i64->ptr', ['+', ['ptr->i64', br], [shl, ['and', tail, 255], 4]]]]
                ],
                [store, i64, p, 0, ['+', [load, i64, ['i64->ptr', r], 4288], ['*', bid, 69632]]],
                [store, i32, p, 8, [trunc, i32, 69632]],
                [store, i16, p, 12, [trunc, i16, bid]],
                [store, i64, ['i64->ptr', r], 4296, ['and', ['+', tail, 1], 65535]],
                ['store-rel', i16, br, 14, [trunc, i16, ['+', tail, 1]]]
            ]
        ],
        [
            routine,
            "rt_acr_udp_sqe",
            [[r, i64], [fd, i64], [msg, i64], [id, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                [
                    'and',
                    ['>=', [call, "rt_acr_uring_pending", r], [call, "rt_acr_uring_batch_limit", r]],
                    ['==', [call, "rt_acr_uring_flush_locked", r], 0]
                ],
                [ret, 0]
            ],
            [
                'let*',
                [
                    [st, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 64]]],
                    [seq, i64, [zext, i64, [load, i32, st, 0]]],
                    [slot, i64, ['and', seq, [load, i64, ['i64->ptr', r], 80]]],
                    [p, ptr, ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 24], [shl, slot, 6]]]]
                ],
                [memset, p, 0, 64],
                [store, i64, p, 0, ['or', 139274, [shl, fd, 32]]],
                [store, i64, p, 16, msg],
                [store, i32, p, 24, [trunc, i32, 1]],
                [store, i64, p, 32, id],
                [store, i16, p, 40, [trunc, i16, 2]],
                [
                    store,
                    i32,
                    ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 72], [shl, slot, 2]]],
                    0,
                    [trunc, i32, slot]
                ],
                ['store-rel', i32, st, 0, [trunc, i32, ['+', seq, 1]]],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_udp_ring_dispose",
            [[r, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [a, i64, [load, i64, ['i64->ptr', r], 4256]],
                    [br, i64, [load, i64, ['i64->ptr', r], 4280]],
                    [idx, i64, [load, i64, ['i64->ptr', r], 4272]]
                ],
                [
                    while,
                    ['!=', a, 0],
                    [
                        'let',
                        [[next, i64, [load, i64, ['i64->ptr', a], 0]]],
                        ['call-void', "rt_acr_udp_release_msg", a],
                        ['call-void', "rt_acr_udp_free_fifo", a],
                        ['set!', a, next]
                    ]
                ],
                ['if', ['!=', idx, 0], ['sys-void', munmap, idx, 524288]],
                [
                    'if',
                    ['and', ['>', br, 0], ['==', [load, i64, ['i64->ptr', r], 4264], 0]],
                    [
                        progn,
                        ['sys-void', munmap, [load, i64, ['i64->ptr', r], 4288], 17825792],
                        ['sys-void', munmap, br, 4096]
                    ]
                ]
            ]
        ]
    ].

%% Emit a live loopback probe so kernels with only single-shot RECVMSG retain readiness I/O.
xa_acr_udp_probe_routines() ->
    [
        [
            routine,
            "rt_acr_udp_probe",
            [[r, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[fd, i64, [sys, socket, 2, 526338, 0]]],
                ['if', ['<', fd, 0], [ret, 0]],
                ['let', [[ok, i64, [call, "rt_acr_udp_probe_fd", r, fd]]], ['sys-void', close, fd], [ret, ok]]
            ]
        ],
        [
            routine,
            "rt_acr_udp_probe_fd",
            [[r, i64], [fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[sa, i64, ['ptr->i64', [alloca, 16]]], [alen, i64, ['ptr->i64', [alloca, 8]]]],
                [store, i64, ['i64->ptr', sa], 0, ['or', 2, [shl, 16777343, 32]]],
                [store, i64, ['i64->ptr', sa], 8, 0],
                [store, i32, ['i64->ptr', alen], 0, [trunc, i32, 16]],
                [
                    'if',
                    [
                        'or',
                        ['<', [sys, bind, fd, sa, 16], 0],
                        ['<', [call, "rt_acr_sys_getsockname", fd, sa, alen], 0],
                        ['!=', [sys, sendto, fd, sa, 1, 16448, sa, 16], 1],
                        ['==', [call, "rt_acr_udp_ring_setup", r], 0]
                    ],
                    [ret, 0]
                ],
                [
                    'let',
                    [[m, i64, [sys, mmap, 0, 4096, 3, 34, -1, 0]]],
                    ['if', ['<=', m, 0], [ret, 0]],
                    [store, i32, ['i64->ptr', m], 8, [trunc, i32, 28]],
                    [
                        'let',
                        [[bits, i64, 0], [i, i64, 0]],
                        [
                            'if',
                            ['!=', [call, "rt_acr_udp_sqe", r, fd, m, 1], 0],
                            [
                                progn,
                                ['call-void', "rt_acr_uring_submit_wait", r, 1, 100000000],
                                ['set!', bits, [call, "rt_acr_udp_probe_cq", r, 0]],
                                [
                                    'if',
                                    ['==', ['and', bits, 2], 0],
                                    [
                                        'if',
                                        ['!=', [call, "rt_acr_uring_put_locked", r, 14, -1, 1, 2], 0],
                                        [
                                            while,
                                            ['and', ['<', i, 3], ['==', ['and', bits, 2], 0]],
                                            ['call-void', "rt_acr_uring_submit_wait", r, [call, "rt_acr_uring_pending", r], 10000000],
                                            ['set!', bits, [call, "rt_acr_udp_probe_cq", r, bits]],
                                            ['set!', i, ['+', i, 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', ['and', bits, 2], 0],
                            ['sys-void', munmap, m, 4096],
                            [store, i64, ['i64->ptr', r], 4264, 1]
                        ],
                        [ret, ['if', ['==', bits, 3], 1, 0]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_udp_probe_cq",
            [[r, i64], [bits0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [ch, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 96]]],
                    [h, i64, [zext, i64, [load, i32, ch, 0]]],
                    ['end', i64, [zext, i64, ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 104]], 0]]],
                    [cq, i64, [load, i64, ['i64->ptr', r], 112]],
                    [bits, i64, bits0]
                ],
                [
                    while,
                    ['!=', h, 'end'],
                    [
                        'let',
                        [[p, ptr, ['i64->ptr', ['+', cq, [shl, ['and', h, [load, i64, ['i64->ptr', r], 120]], 4]]]]],
                        [
                            'if',
                            ['==', [load, i64, p, 0], 1],
                            [
                                'let',
                                [[flags, i64, [zext, i64, [load, i32, p, 12]]]],
                                ['if', ['==', ['and', flags, 2], 0], ['set!', bits, ['or', bits, 2]]],
                                [
                                    'if',
                                    ['and', ['==', ['and', flags, 3], 3], ['>=', [sext, i64, [load, i32, p, 8]], 45]],
                                    ['set!', bits, ['or', bits, 1]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', h, ['and', ['+', h, 1], 4294967295]]
                ],
                ['store-rel', i32, ch, 0, [trunc, i32, h]],
                [ret, bits]
            ]
        ]
    ].

%% Emit the issuer's bounded drain before it destroys a Phase 3 ring.
xa_acr_p3_retire_routines() ->
    [
        [
            routine,
            "rt_acr_p3_discard_sq",
            [[r, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                [
                    'and',
                    ['==', [load, i64, ['i64->ptr', r], 4240], 0],
                    ['==', [load, i64, ['i64->ptr', r], 4256], 0]
                ],
                [ret]
            ],
            [
                'let*',
                [
                    [head, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 56]]],
                    [tail, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 64]]],
                    [i, i64, [zext, i64, ['load-acq', i32, head, 0]]],
                    ['end', i64, [zext, i64, [load, i32, tail, 0]]]
                ],
                [
                    while,
                    ['!=', i, 'end'],
                    [
                        'let*',
                        [
                            [slot, i64, ['and', i, [load, i64, ['i64->ptr', r], 80]]],
                            [p, ptr, ['i64->ptr', ['+', [load, i64, ['i64->ptr', r], 24], [shl, slot, 6]]]],
                            [op, i64, [zext, i64, [load, i8, p, 0]]],
                            [id, i64, [load, i64, p, 32]]
                        ],
                        ['if', ['==', op, 47], [call, "rt_acr_zc_cqe", r, id, -125, 0]],
                        [
                            'if',
                            ['==', op, 10],
                            [
                                'let',
                                [[a, i64, [call, "rt_acr_udp_cqe_record", r, ['-', ['and', id, 131071], 1], id]]],
                                [
                                    'if',
                                    ['!=', a, 0],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', a], 32, ['and', [load, i64, ['i64->ptr', a], 32], 12]],
                                        [store, i64, ['i64->ptr', a], 24, 0],
                                        [store, i64, ['i64->ptr', r], 4264, ['-', [load, i64, ['i64->ptr', r], 4264], 1]],
                                        ['call-void', "rt_acr_p3_stat", r, 46, -1]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['set!', i, ['and', ['+', i, 1], 4294967295]]
                ],
                ['store-rel', i32, tail, 0, ['load-acq', i32, head, 0]]
            ]
        ],
        [
            routine,
            "rt_acr_p3_cancel",
            [[sb, i64], [r, i64], [id, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [head, i64, [load, i64, ['i64->ptr', r], 56]],
                    [tail, i64, [load, i64, ['i64->ptr', r], 64]],
                    [seq, i64, [zext, i64, ['load-acq', i32, ['i64->ptr', head], 0]]],
                    [wake, i64, wake0],
                    [retry, i64, 0]
                ],
                ['call-void', "rt_acr_uring_sqe", r, seq, 14, -1, id, ['xor', id, -1]],
                [store, i64, ['i64->ptr', r], 256, ['+', [load, i64, ['i64->ptr', r], 256], 1]],
                ['store-rel', i32, ['i64->ptr', tail], 0, [trunc, i32, ['+', seq, 1]]],
                [
                    while,
                    ['and', ['<', retry, 4], ['!=', [call, "rt_acr_uring_pending", r], 0]],
                    [call, "rt_acr_uring_enter", r, 1, 0, 1, 0, 0],
                    ['set!', wake, [call, "rt_acr_uring_harvest_locked", sb, r, wake]],
                    ['set!', retry, ['+', retry, 1]]
                ],
                ['store-rel', i32, ['i64->ptr', tail], 0, ['load-acq', i32, ['i64->ptr', head], 0]],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_p3_cancel_writes",
            [[sb, i64], [r, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[p, i64, [load, i64, ['i64->ptr', r], 4240]], [wake, i64, wake0]],
                [
                    while,
                    ['!=', p, 0],
                    [
                        'if',
                        [
                            'and',
                            ['!=', ['and', [load, i64, ['i64->ptr', p], 16], 1], 0],
                            ['==', [load, i64, ['i64->ptr', p], 24], 0]
                        ],
                        [
                            progn,
                            [store, i64, ['i64->ptr', p], 24, 1],
                            ['set!', wake, [call, "rt_acr_p3_cancel", sb, r, [load, i64, ['i64->ptr', p], 8], wake]],
                            ['set!', p, [load, i64, ['i64->ptr', r], 4240]]
                        ],
                        ['set!', p, [load, i64, ['i64->ptr', p], 0]]
                    ]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_p3_retire",
            [[sb, i64], [r, i64], [wake0, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                [
                    'and',
                    ['==', [load, i64, ['i64->ptr', r], 4240], 0],
                    ['==', [load, i64, ['i64->ptr', r], 4264], 0]
                ],
                [progn, ['call-void', "rt_acr_udp_spill_all", r], [ret, wake0]]
            ],
            [store, i64, ['i64->ptr', r], 4304, 1],
            [
                'if',
                ['!=', [load, i64, ['i64->ptr', r], 4312], 0],
                [progn, ['call-void', "rt_acr_udp_spill_all", r], [ret, wake0]]
            ],
            [
                'let',
                [[a, i64, [load, i64, ['i64->ptr', r], 4256]], [wake, i64, wake0], [i, i64, 0]],
                [
                    'if',
                    ['!=', [call, "rt_acr_uring_cq_ready", r], 0],
                    ['set!', wake, [call, "rt_acr_uring_harvest_locked", sb, r, wake]]
                ],
                ['set!', wake, [call, "rt_acr_p3_cancel_writes", sb, r, wake]],
                [
                    while,
                    ['!=', a, 0],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', a], 32], 1], 0],
                        ['set!', wake, [call, "rt_acr_p3_cancel", sb, r, [load, i64, ['i64->ptr', a], 24], wake]]
                    ],
                    ['set!', a, [load, i64, ['i64->ptr', a], 0]]
                ],
                [
                    while,
                    ['<', i, 8],
                    [
                        'if',
                        ['!=', [call, "rt_acr_uring_cq_ready", r], 0],
                        ['set!', wake, [call, "rt_acr_uring_harvest_locked", sb, r, wake]]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['==', [load, i64, ['i64->ptr', r], 4240], 0],
                            ['==', [load, i64, ['i64->ptr', r], 4264], 0]
                        ],
                        [break]
                    ],
                    ['call-void', "rt_acr_uring_wait", r, 10000000],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    'if',
                    ['!=', [call, "rt_acr_uring_cq_ready", r], 0],
                    ['set!', wake, [call, "rt_acr_uring_harvest_locked", sb, r, wake]]
                ],
                ['call-void', "rt_acr_udp_spill_all", r],
                [ret, wake]
            ]
        ]
    ].

%% Emit ring creation, per-shard ring setup, queue reset and deferred ring enable.
% local
xa_acr_reactor_uring_setup_routines() ->
    [
        [
            routine,
            "rt_acr_uring_open",
            [['$x7', multi, mode]],
            i64,
            [
                '$x8',
                [
                    test_gen,
                    [
                        call,
                        "rt_acr_parse_env_u64",
                        ['val->i64', [data, "acr_d_env_uring_test_gen"]],
                        25,
                        0,
                        0,
                        2147483646
                    ],
                    test_fail,
                    [
                        call,
                        "rt_acr_parse_env_u64",
                        ['val->i64', [data, "acr_d_env_uring_test_fail"]],
                        32,
                        0,
                        0,
                        2147483646
                    ],
                    p,
                    ['ptr->i64', [alloca, 120]],
                    probe,
                    ['ptr->i64', [alloca, 136]],
                    ops,
                    ['$x12', multi, 15, 8],
                    i,
                    0
                ],
                [while, ['<', i, 120], [store, i64, ['i64->ptr', p], i, 0], ['set!', i, ['+', i, 8]]],
                ['if', ['!=', mode, 0], [store, i32, ['i64->ptr', p], 8, [trunc, i32, ['or', mode, 64]]]],
                [
                    '$x8',
                    [fd, [call, "rt_acr_sys_io_uring_setup", 256, p], feat, ['$x29', ['i64->ptr', p], 20]],
                    ['if', ['<', fd, 0], [ret, 0]],
                    ['set!', i, 0],
                    [
                        while,
                        ['<', i, ['+', 16, [shl, ops, 3]]],
                        [store, i64, ['i64->ptr', probe], i, 0],
                        ['set!', i, ['+', i, 8]]
                    ],
                    [
                        '$x8',
                        [cancel, ['-', ops, 1], off, ['+', 16, [shl, cancel, 3]]],
                        [
                            '$x11',
                            [
                                'or',
                                ['!=', ['and', feat, 258], 258],
                                ['<', [call, "rt_acr_sys_io_uring_register", fd, 8, probe, ops], 0],
                                ['<', ['$x5', ['i64->ptr', probe], 1], ops],
                                ['!=', ['$x5', ['i64->ptr', probe], 64], 6],
                                ['!=', ['$x5', ['i64->ptr', probe], off], cancel],
                                ['==', ['and', [zext, i64, [load, i16, ['i64->ptr', probe], 66]], 1], 0],
                                ['==', ['and', [zext, i64, [load, i16, ['i64->ptr', probe], ['+', off, 2]]], 1], 0],
                                ['and', ['==', mode, 0], ['<', [call, "rt_acr_sys_io_uring_enter", fd, 0, 0, 0, 0, 0], 0]]
                            ],
                            ['sys-void', close, fd],
                            [ret, 0]
                        ]
                    ],
                    [
                        '$x8',
                        [
                            ne,
                            [zext, i64, [load, i32, ['i64->ptr', p], 0]],
                            nc,
                            ['$x29', ['i64->ptr', p], 4],
                            arr,
                            ['$x29', ['i64->ptr', p], 64],
                            cqe,
                            ['$x29', ['i64->ptr', p], 100],
                            sl,
                            ['+', arr, ['*', ne, 4]],
                            cl,
                            ['+', cqe, ['*', nc, 16]],
                            one,
                            ['and', feat, 1],
                            slen,
                            ['if', ['and', ['!=', one, 0], ['>', cl, sl]], cl, sl],
                            elen,
                            ['*', ne, 64],
                            r,
                            0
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
                        ['set!', r, [sys, mmap, 0, 8192, 3, 34, -1, 0]],
                        ['if', ['<=', r, 0], [progn, ['sys-void', close, fd], [ret, 0]]],
                        [
                            '$x3',
                            ['i64->ptr', r],
                            0,
                            fd,
                            32,
                            slen,
                            40,
                            cl,
                            48,
                            elen,
                            224,
                            ['+', r, 384],
                            232,
                            ['if', ['==', mode, 0], 1, 0],
                            240,
                            mode
                        ],
                        [
                            '$x12',
                            ['and', mode, 8192],
                            [
                                store,
                                i64,
                                ['i64->ptr', r],
                                4184,
                                ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_batch_on"]], 0]
                            ]
                        ],
                        [
                            '$x9',
                            [sq, [sys, mmap, 0, slen, 3, 1, fd, 0]],
                            ['$x11', ['<=', sq, 0], ['call-void', "rt_acr_uring_dispose", r], [ret, 0]],
                            [store, i64, ['i64->ptr', r], 8, sq],
                            [
                                '$x9',
                                [cq, ['$x12', one, sq, [sys, mmap, 0, cl, 3, 1, fd, 134217728]]],
                                ['$x11', ['<=', cq, 0], ['call-void', "rt_acr_uring_dispose", r], [ret, 0]],
                                [store, i64, ['i64->ptr', r], 16, cq],
                                [
                                    '$x9',
                                    [es, [sys, mmap, 0, elen, 3, 1, fd, 268435456]],
                                    ['$x11', ['<=', es, 0], ['call-void', "rt_acr_uring_dispose", r], [ret, 0]],
                                    [store, i64, ['i64->ptr', r], 24, es]
                                ]
                            ],
                            [
                                '$x8',
                                [
                                    cq,
                                    ['$x6', r, 16],
                                    sm,
                                    ['$x29', ['i64->ptr', ['+', sq, ['$x29', ['i64->ptr', p], 48]]], 0],
                                    cm,
                                    ['$x29', ['i64->ptr', ['+', cq, ['$x29', ['i64->ptr', p], 88]]], 0]
                                ],
                                [
                                    '$x11',
                                    [
                                        'or',
                                        ['!=', sm, ['-', ne, 1]],
                                        ['!=', cm, ['-', nc, 1]],
                                        ['!=', ['$x29', ['i64->ptr', ['+', sq, ['$x29', ['i64->ptr', p], 52]]], 0], ne],
                                        ['!=', ['$x29', ['i64->ptr', ['+', cq, ['$x29', ['i64->ptr', p], 92]]], 0], nc]
                                    ],
                                    ['call-void', "rt_acr_uring_dispose", r],
                                    [ret, 0]
                                ],
                                [
                                    '$x3',
                                    ['i64->ptr', r],
                                    56,
                                    ['+', sq, ['$x29', ['i64->ptr', p], 40]],
                                    64,
                                    ['+', sq, ['$x29', ['i64->ptr', p], 44]],
                                    168,
                                    ['+', sq, ['$x29', ['i64->ptr', p], 56]],
                                    72,
                                    ['+', sq, arr],
                                    80,
                                    sm,
                                    88,
                                    ne,
                                    96,
                                    ['+', cq, ['$x29', ['i64->ptr', p], 80]],
                                    104,
                                    ['+', cq, ['$x29', ['i64->ptr', p], 84]],
                                    112,
                                    ['+', cq, cqe],
                                    120,
                                    cm,
                                    136,
                                    ['+', cq, ['$x29', ['i64->ptr', p], 96]]
                                ]
                            ],
                            ['$x3', ['i64->ptr', r], 128, test_gen, 160, test_fail],
                            [ret, r]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_init_shards",
            [['$x7', shards, ns]],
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
                        '$x9',
                        [ring, [call, "rt_acr_uring_open", 0, 0]],
                        [
                            '$x13',
                            ring,
                            [
                                progn,
                                [
                                    while,
                                    ['>', i, 0],
                                    ['set!', i, ['-', i, 1]],
                                    [
                                        '$x9',
                                        [sb, ['+', shards, [shl, i, 7]]],
                                        ['call-void', "rt_acr_uring_dispose", ['$x6', sb, 40]],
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
            [['$x7', sb, w]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [last, ['$x6', sb, 56]],
                [store, i64, ['i64->ptr', w], 96, 0],
                [store, i64, ['i64->ptr', sb], 56, w],
                [
                    '$x13',
                    last,
                    [progn, [store, i64, ['i64->ptr', sb], 48, w], ['call-void', "rt_acr_uring_kick", sb]],
                    [store, i64, ['i64->ptr', last], 96, w]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_enable_locked",
            [[r, i64]],
            i64,
            ['$x12', [load, i64, ['i64->ptr', r], 232], [ret, 1]],
            [
                '$x9',
                [rc, [call, "rt_acr_sys_io_uring_register", ['$x6', r, 0], 12, 0, 0]],
                ['$x11', ['<', rc, 0], ['store-rel', i64, ['i64->ptr', r], 216, 1], [ret, 0]]
            ],
            ['store-rel', i64, ['i64->ptr', r], 232, 1],
            [ret, 1]
        ]
    ].

%% Emit ring mode probing, SQE reservation, flushing and the overflow SQ queue.
% local
xa_acr_reactor_uring_queue_routines() ->
    [
        [
            routine,
            "rt_acr_uring_probe_mode",
            [[mode, i64]],
            i64,
            [
                impl,
                [apple, [ret, 0]],
                [android, [ret, 0]],
                [
                    portable,
                    [
                        '$x9',
                        [r, [call, "rt_acr_uring_open", 1, mode], ok, 0],
                        ['if', ['==', r, 0], [ret, 0]],
                        [
                            '$x9',
                            [
                                ev,
                                ['$x12', [call, "rt_acr_uring_enable_locked", r], [call, "rt_acr_sys_eventfd2", 1, 526336], -1]
                            ],
                            [
                                'if',
                                ['>=', ev, 0],
                                [
                                    'let',
                                    [[ts, ptr, [alloca, 16]], [arg, ptr, [alloca, 24]]],
                                    ['call-void', "rt_acr_uring_sqe", r, 0, 6, ev, 4294967297, 1],
                                    ['store-rel', i32, ['i64->ptr', ['$x6', r, 64]], 0, [trunc, i32, 1]],
                                    ['$x3', ts, 0, 0, 8, 100000000],
                                    ['$x3', arg, 0, 0, 8, 0, 16, ['ptr->i64', ts]],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['>=', [call, "rt_acr_sys_io_uring_enter", ['$x6', r, 0], 1, 1, 9, ['ptr->i64', arg], 24], 0],
                                            ['!=', ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 104]], 0], [trunc, i32, 0]]
                                        ],
                                        [
                                            'let',
                                            [[c, ptr, ['i64->ptr', ['$x6', r, 112]]]],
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
            i64,
            [
                '$x14',
                [
                    'and',
                    [
                        '!=',
                        [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring_defer"]], 25, 1, 0, 1],
                        0
                    ],
                    ['!=', [call, "rt_acr_uring_probe_mode", 12800], 0]
                ],
                12801
            ],
            ['$x12', [call, "rt_acr_uring_probe_mode", 768], [ret, 769]],
            [ret, [call, "rt_acr_uring_probe_mode", 0]]
        ],
        [
            routine,
            "rt_acr_uring_probe_multi",
            nil,
            i64,
            [ret, ['$x12', [call, "rt_acr_uring_choose_mode"], 1, 0]]
        ],
        [
            routine,
            "rt_acr_uring_put_locked",
            [['$x7', r, op, fd, arg, id]],
            i64,
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0], [ret, 0]],
            [
                'if',
                [
                    'and',
                    ['>=', [call, "rt_acr_uring_pending", r], [call, "rt_acr_uring_batch_limit", r]],
                    ['==', [call, "rt_acr_uring_flush_locked", r], 0]
                ],
                [ret, 0]
            ],
            [
                'let*',
                [[st, ptr, ['i64->ptr', ['$x6', r, 64]]], [tail, i64, [zext, i64, [load, i32, st, 0]]]],
                ['call-void', "rt_acr_uring_sqe", r, tail, op, fd, arg, id],
                ['store-rel', i32, st, 0, [trunc, i32, ['+', tail, 1]]],
                [ret, ['+', tail, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_uring_pending",
            [[r, i64]],
            i64,
            [
                ret,
                [
                    'and',
                    [
                        '-',
                        [zext, i64, ['load-acq', i32, ['i64->ptr', ['$x6', r, 64]], 0]],
                        [zext, i64, ['load-acq', i32, ['i64->ptr', ['$x6', r, 56]], 0]]
                    ],
                    4294967295
                ]
            ]
        ],
        [routine, "rt_acr_uring_batch_limit", [[r, i64]], i64, [ret, ['$x6', r, 88]]],
        [
            routine,
            "rt_acr_uring_enter",
            [['$x7', r, n, minc, flags, arg, len]],
            i64,
            [
                '$x9',
                [rc, [call, "rt_acr_sys_io_uring_enter", ['$x6', r, 0], n, minc, flags, arg, len]],
                ['if', ['==', rc, -17], [xadd, i64, ['i64->ptr', ['sym-addr', "acr_uring_eexist"]], 0, 1]],
                [ret, rc]
            ]
        ],
        [
            routine,
            "rt_acr_uring_flush_locked",
            [[r, i64]],
            i64,
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0], [ret, 0]],
            [
                '$x9',
                [n, [call, "rt_acr_uring_pending", r]],
                [
                    while,
                    ['!=', n, 0],
                    [
                        '$x9',
                        [rc, [call, "rt_acr_uring_enter", r, n, 0, ['if', ['>', ['$x6', r, 256], 0], 1, 0], 0, 0]],
                        ['$x15', ['==', rc, -16], rc, [call, "rt_acr_uring_enter", r, n, 0, 1, 0, 0]],
                        [
                            '$x11',
                            ['and', ['<', rc, 0], ['!=', rc, -4]],
                            ['store-rel', i64, ['i64->ptr', r], 216, 1],
                            [ret, 0]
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
                    ['$x9', [next, [load, i64, ['i64->ptr', b], 0]], ['sys-void', munmap, b, 4096], ['set!', b, next]]
                ],
                [store, i64, first, 0, 0],
                ['store-rel', i64, first, 8, 0],
                [store, i64, ['i64->ptr', r], 224, ['+', r, 384]]
            ]
        ],
        [
            routine,
            "rt_acr_uring_enqueue_locked",
            [['$x7', r, id, out]],
            i64,
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0], [ret, 0]],
            [
                '$x8',
                [b, ['$x6', r, 224], n, [load, i64, ['i64->ptr', b], 8]],
                [
                    'if',
                    ['==', n, ['if', ['==', b, ['+', r, 384]], 229, 255]],
                    [
                        '$x9',
                        [next, [sys, mmap, 0, 4096, 3, 34, -1, 0]],
                        ['$x11', ['<=', next, 0], ['store-rel', i64, ['i64->ptr', r], 216, 1], [ret, 0]],
                        [store, i64, ['i64->ptr', b], 0, next],
                        [store, i64, ['i64->ptr', r], 224, next],
                        ['$x10', b, next, n, 0]
                    ]
                ],
                [
                    'let',
                    [[entry, ptr, ['i64->ptr', ['+', ['+', b, 16], [shl, n, 4]]]]],
                    ['$x3', entry, 0, id, 8, out]
                ],
                ['store-rel', i64, ['i64->ptr', b], 8, ['+', n, 1]],
                ['if', ['<', id, 0], [store, i64, ['i64->ptr', r], 256, ['+', ['$x6', r, 256], 1]]],
                ['if', ['<', id, 0], ['store-rel', i64, ['i64->ptr', r], 288, ['+', ['$x6', r, 288], 1]]],
                [ret, 1]
            ]
        ]
    ].

%% Emit submission, cross-thread kicks, eventfd draining and fd unwatch/forget.
% local
xa_acr_reactor_uring_submit_routines() ->
    [
        [
            routine,
            "rt_acr_uring_stage_batch_locked",
            [['$x7', sb, r]],
            i64,
            ['if', ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0], [ret, 0]],
            [
                '$x9',
                [
                    b,
                    ['+', r, 384],
                    owner,
                    [load, i64, ['i64->ptr', sb], 64],
                    tbl,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]
                ],
                [
                    while,
                    ['!=', b, 0],
                    [
                        '$x9',
                        [i, 0, n, [load, i64, ['i64->ptr', b], 8]],
                        [
                            while,
                            ['<', i, n],
                            [
                                'let*',
                                [[entry, ptr, ['i64->ptr', ['+', ['+', b, 16], [shl, i, 4]]]], [id, i64, [load, i64, entry, 0]]],
                                [
                                    'if',
                                    ['<', id, 0],
                                    ['$x13', [call, "rt_acr_uring_put_locked", r, 14, -1, ['xor', id, -1], id], [ret, 0]],
                                    [
                                        '$x12',
                                        ['and', id, 4611686018427387904],
                                        ['$x13', [call, "rt_acr_upb_sqe_locked", r, id, [load, i64, entry, 8]], [ret, 0]],
                                        [
                                            '$x8',
                                            [fd, ['-', ['and', id, 131071], 1], sp, ['+', tbl, [shl, fd, 6]]],
                                            [
                                                'if',
                                                [
                                                    'and',
                                                    ['==', ['and', ['load-acq', i64, ['i64->ptr', sp], 16], 65535], owner],
                                                    ['==', [load, i64, ['i64->ptr', sp], 24], id]
                                                ],
                                                [
                                                    '$x9',
                                                    [arg, ['$x28', ['or', 8219, [load, i64, entry, 8]], 32, 1]],
                                                    ['$x13', [call, "rt_acr_uring_put_locked", r, 6, fd, arg, id], [ret, 0]],
                                                    [store, i64, ['i64->ptr', sp], 48, 1],
                                                    [store, i64, ['i64->ptr', r], 264, ['+', ['$x6', r, 264], 1]]
                                                ]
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
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_acr_uring_submit_locked",
            [['$x7', sb, r]],
            i64,
            [
                '$x9',
                [tk, ['$x6', r, 288]],
                [
                    'if',
                    [
                        'or',
                        ['==', [call, "rt_acr_uring_stage_batch_locked", sb, r], 0],
                        ['==', [call, "rt_acr_uring_flush_locked", r], 0]
                    ],
                    [ret, 0]
                ],
                [tailcall, "rt_acr_uring_drain_locked", r, tk]
            ]
        ],
        [
            routine,
            "rt_acr_uring_poll_submit_locked",
            [['$x7', sb, r]],
            i64,
            [
                '$x16',
                ['or', ['==', ['$x6', r, 4184], 0], ['!=', ['$x6', r, 256], 0], ['!=', ['$x6', r, 312], 0]],
                "rt_acr_uring_submit_locked",
                sb,
                r
            ],
            [tailcall, "rt_acr_uring_stage_batch_locked", sb, r]
        ],
        [
            routine,
            "rt_acr_uring_local_p",
            [[sb, i64]],
            i64,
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
                '$x9',
                [owner, [load, i64, ['i64->ptr', sb], 64]],
                [
                    '$x12',
                    owner,
                    [
                        'let',
                        [[warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]]],
                        [
                            '$x12',
                            warr,
                            [
                                '$x9',
                                [target, ['+', warr, ['*', ['-', owner, 1], 192]]],
                                [fence],
                                [
                                    'if',
                                    ['==', ['load-acq', i64, ['i64->ptr', target], 176], 1],
                                    [
                                        '$x9',
                                        [mode, [call, "rt_acr_claim_worker_wake_ex", target]],
                                        ['if', ['!=', mode, 0], ['call-void', "rt_acr_signal_worker", target, mode]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let',
                [[one, ptr, [alloca, 8]], [fd, i64, [load, i64, ['i64->ptr', sb], 16]]],
                [store, i64, one, 0, 1],
                [
                    '$x9',
                    [rc, [sys, write, fd, ['ptr->i64', one], 8]],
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
                '$x8',
                [buf, ['ptr->i64', [alloca, 8]], fd, [load, i64, ['i64->ptr', sb], 16], rc, [sys, read, fd, buf, 8]],
                [while, ['==', rc, -4], ['set!', rc, [sys, read, fd, buf, 8]]]
            ]
        ],
        [
            routine,
            "rt_acr_uring_unwatch_locked",
            [['$x7', r, sp]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [p, [load, i64, ['i64->ptr', sp], 32], n, ['$x6', sp, 40]],
                ['if', ['!=', p, 0], [store, i64, ['i64->ptr', p], 40, n], [store, i64, ['i64->ptr', r], 184, n]],
                ['if', ['!=', n, 0], [store, i64, ['i64->ptr', n], 32, p]],
                ['$x3', ['i64->ptr', sp], 24, 0, 48, 0, 56, 0]
            ]
        ],
        [
            routine,
            "rt_acr_uring_cancel_token_locked",
            [['$x7', r, id]],
            i64,
            [tailcall, "rt_acr_uring_enqueue_locked", r, ['xor', id, -1], 0]
        ],
        [
            routine,
            "rt_acr_uring_forget_locked",
            [['$x7', sb, fd]],
            i64,
            [
                '$x8',
                [
                    owner,
                    [load, i64, ['i64->ptr', sb], 64],
                    r,
                    ['$x13', owner, 0, [load, i64, ['i64->ptr', sb], 48]],
                    sp,
                    [call, "rt_acr_reactor_fdst_ptr", fd]
                ],
                ['if', ['or', ['==', r, 0], ['==', sp, 0], ['u>=', fd, 65536]], [ret, 0]],
                [
                    '$x9',
                    [
                        id,
                        [load, i64, ['i64->ptr', sp], 24],
                        armed,
                        ['$x6', sp, 48],
                        q,
                        [call, "rt_acr_upb_forget_locked", sb, r, fd]
                    ],
                    ['$x12', ['$x6', r, 4272], ['set!', q, ['or', q, [call, "rt_acr_udp_forget", sb, r, fd]]]],
                    ['$x12', ['and', q, 2], [ret, 1]],
                    [
                        '$x11',
                        ['==', id, 0],
                        ['if', ['and', ['==', q, 1], ['==', [call, "rt_acr_uring_submit_locked", sb, r], 0]], [ret, 1]],
                        [ret, ['load-acq', i64, ['i64->ptr', r], 216]]
                    ],
                    ['call-void', "rt_acr_uring_unwatch_locked", r, sp],
                    [store, i64, ['i64->ptr', r], 208, ['+', ['$x6', r, 208], 1]],
                    [
                        '$x12',
                        armed,
                        [
                            progn,
                            ['$x13', [call, "rt_acr_uring_cancel_token_locked", r, id], [ret, 1]],
                            [
                                '$x12',
                                [call, "rt_acr_uring_local_p", sb],
                                ['$x13', [call, "rt_acr_uring_submit_locked", sb, r], [ret, 1]],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', r], 248, ['+', ['$x6', r, 248], 1]],
                                    ['call-void', "rt_acr_uring_kick", sb]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['==', q, 1], ['==', armed, 0], ['==', [call, "rt_acr_uring_submit_locked", sb, r], 0]],
                        [ret, 1]
                    ],
                    [ret, ['load-acq', i64, ['i64->ptr', r], 216]]
                ]
            ]
        ]
    ].

%% Emit multishot watch arming, refresh, writer release and ring migration.
% local
xa_acr_reactor_uring_watch_routines() ->
    [
        [
            routine,
            "rt_acr_uring_watch_locked",
            [['$x7', r, sp, fd, out]],
            i64,
            ['if', ['u>=', fd, 65536], [ret, 0]],
            [
                '$x9',
                [old_id, [load, i64, ['i64->ptr', sp], 24]],
                [
                    '$x12',
                    old_id,
                    [
                        progn,
                        ['$x14', ['==', out, ['$x6', sp, 56]], 1],
                        [
                            '$x14',
                            [
                                'and',
                                ['!=', ['$x6', sp, 48], 0],
                                ['==', [call, "rt_acr_uring_cancel_token_locked", r, old_id], 0]
                            ],
                            0
                        ]
                    ]
                ]
            ],
            [
                '$x8',
                [gen, ['+', ['$x6', r, 128], 1], id, ['$x28', gen, 17, ['+', fd, 1]]],
                ['$x11', ['>=', gen, 8796093022208], ['store-rel', i64, ['i64->ptr', r], 216, 1], [ret, 0]],
                ['$x13', [call, "rt_acr_uring_enqueue_locked", r, id, out], [ret, 0]],
                [
                    '$x9',
                    [st, [zext, i64, [load, i32, ['i64->ptr', sp], 0]]],
                    [
                        '$x13',
                        [load, i64, ['i64->ptr', sp], 24],
                        [
                            '$x9',
                            [old, ['$x6', r, 184]],
                            ['$x3', ['i64->ptr', sp], 32, 0, 40, old],
                            ['$x12', old, [store, i64, ['i64->ptr', old], 32, sp]],
                            [store, i64, ['i64->ptr', r], 184, sp]
                        ]
                    ],
                    [
                        '$x13',
                        ['and', st, 64],
                        [
                            progn,
                            [
                                'store-rel',
                                i32,
                                ['i64->ptr', sp],
                                4,
                                [trunc, i32, ['and', ['+', ['$x29', ['i64->ptr', sp], 4], 1], 2147483647]]
                            ],
                            [store, i32, ['i64->ptr', sp], 0, [trunc, i32, ['or', st, 64]]]
                        ]
                    ],
                    ['$x3', ['i64->ptr', sp], 24, id, 48, 0, 56, out]
                ],
                ['$x3', ['i64->ptr', r], 128, gen, 192, ['+', ['$x6', r, 192], 1]],
                [
                    '$x9',
                    [inject, ['$x6', r, 160]],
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
            [['$x7', r, sp, fd, more]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [w, [load, i64, ['i64->ptr', sp], 8], active, 0, out, 0],
                [
                    while,
                    ['!=', w, 0],
                    [
                        '$x11',
                        ['==', ['$x6', w, 112], 2],
                        ['$x10', active, 1, out, ['and', [load, i64, ['i64->ptr', w], 24], 4]],
                        ['$x12', out, [break]]
                    ],
                    ['set!', w, [load, i64, ['i64->ptr', w], 120]]
                ],
                ['$x13', more, ['call-void', "rt_acr_uring_unwatch_locked", r, sp]],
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
            [['$x7', sb, w]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['and', ['==', ['$x6', w, 112], 2], ['!=', ['and', [load, i64, ['i64->ptr', w], 24], 4], 0]],
                [
                    '$x8',
                    [
                        r,
                        [load, i64, ['i64->ptr', sb], 48],
                        fd,
                        [load, i64, ['i64->ptr', w], 16],
                        sp,
                        [call, "rt_acr_reactor_fdst_ptr", fd]
                    ],
                    [
                        '$x11',
                        ['and', ['!=', r, 0], ['!=', ['$x6', sp, 56], 0]],
                        ['call-void', "rt_acr_uring_refresh_locked", r, sp, fd, 2],
                        ['if', ['==', [call, "rt_acr_uring_local_p", sb], 0], ['call-void', "rt_acr_uring_kick", sb]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_migrate_locked",
            [['$x7', sb, r, wake0]],
            i64,
            [
                '$x11',
                [
                    'and',
                    ['or', ['!=', ['$x6', r, 4104], 0], ['!=', ['$x6', r, 4240], 0], ['!=', ['$x6', r, 4256], 0]],
                    ['==', [call, "rt_acr_uring_local_p", sb], 0]
                ],
                ['call-void', "rt_acr_uring_kick", sb],
                [ret, wake0]
            ],
            [
                '$x9',
                [wake, wake0, whd, ['+', sb, 24], sp, ['$x6', r, 184]],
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
                    ['set!', sp, ['$x6', sp, 40]]
                ],
                ['set!', wake, [call, "rt_acr_upb_retire_locked", sb, r, wake]],
                ['call-void', "rt_acr_uring_dispose", r],
                ['store-rel', i64, ['i64->ptr', sb], 48, 0],
                [
                    '$x9',
                    [w, ['$x6', whd, 0]],
                    [
                        while,
                        ['!=', w, 0],
                        [
                            '$x9',
                            [n, ['$x6', w, 0]],
                            [
                                '$x11',
                                ['==', ['$x6', w, 112], 2],
                                ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                                [store, i64, ['i64->ptr', w], 112, 0],
                                [
                                    '$x9',
                                    [rc, [call, "rt_acr_reactor_epoll_link_locked", sb, w, 1]],
                                    [
                                        '$x12',
                                        rc,
                                        [progn, ['$x3', ['i64->ptr', w], 48, rc, 0, wake], ['set!', wake, w]],
                                        ['$x12', [load, i64, ['i64->ptr', w], 32], [call, "rt_acr_reactor_heap_push", sb, w]]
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
                    ['$x13', ['$x6', sb, 104], 0, ['$x6', [load, i64, ['i64->ptr', sb], 96], 0]]
                ],
                [ret, wake]
            ]
        ]
    ].

%% Emit CQE harvesting, ring retirement, the bridge poll and completion readiness probes.
% local
xa_acr_reactor_uring_harvest_routines() ->
    [
        [
            routine,
            "rt_acr_uring_harvest_locked",
            [['$x7', sb, r, wake0]],
            i64,
            [
                '$x8',
                [
                    ch,
                    [load, i64, ['i64->ptr', r], 96],
                    h,
                    ['$x29', ['i64->ptr', ch], 0],
                    'end',
                    [zext, i64, ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 104]], 0]],
                    cq,
                    ['$x6', r, 112],
                    cm,
                    ['$x6', r, 120],
                    whd,
                    ['+', sb, 24],
                    owner,
                    [load, i64, ['i64->ptr', sb], 64],
                    tbl,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0],
                    more_count,
                    0,
                    wake,
                    wake0
                ],
                [
                    while,
                    ['!=', h, 'end'],
                    [
                        'let*',
                        [
                            [p, ptr, ['i64->ptr', ['+', cq, [shl, ['and', h, cm], 4]]]],
                            [
                                '$x2',
                                id,
                                [load, i64, p, 0],
                                rev,
                                [sext, i64, [load, i32, p, 8]],
                                more,
                                ['and', [zext, i64, [load, i32, p, 12]], 2]
                            ]
                        ],
                        ['set!', h, ['and', ['+', h, 1], 4294967295]],
                        [
                            '$x11',
                            ['==', id, 0],
                            [store, i64, ['i64->ptr', r], 176, 2],
                            ['if', ['<', rev, 0], ['store-rel', i64, ['i64->ptr', r], 216, 1]],
                            [continue]
                        ],
                        [
                            '$x11',
                            ['<', id, 0],
                            [store, i64, ['i64->ptr', r], 256, ['-', ['$x6', r, 256], 1]],
                            [
                                'if',
                                ['==', rev, -114],
                                [call, "rt_acr_uring_cancel_token_locked", r, ['xor', id, -1]],
                                ['if', ['and', ['<', rev, 0], ['!=', rev, -2]], ['store-rel', i64, ['i64->ptr', r], 216, 1]]
                            ],
                            [continue]
                        ],
                        [
                            '$x12',
                            ['and', id, 4611686018427387904],
                            [
                                progn,
                                [
                                    'set!',
                                    wake,
                                    [call, "rt_acr_upb_cqe_locked", sb, r, id, rev, [zext, i64, [load, i32, p, 12]], wake]
                                ],
                                [continue]
                            ]
                        ],
                        ['$x13', more, [store, i64, ['i64->ptr', r], 264, ['-', ['$x6', r, 264], 1]]],
                        [
                            '$x8',
                            [fd, ['-', ['and', id, 131071], 1], sp, ['if', ['u<', fd, 65536], ['+', tbl, [shl, fd, 6]], 0]],
                            [
                                'if',
                                [
                                    'or',
                                    ['==', sp, 0],
                                    ['!=', ['and', ['load-acq', i64, ['i64->ptr', sp], 16], 65535], owner],
                                    ['!=', [load, i64, ['i64->ptr', sp], 24], id]
                                ],
                                [continue]
                            ],
                            ['$x11', ['<', rev, 0], ['store-rel', i64, ['i64->ptr', r], 216, 1], [break]],
                            ['$x12', more, ['$x23', more_count, 1]],
                            [
                                '$x9',
                                [w, [load, i64, ['i64->ptr', sp], 8], taken, 0],
                                [
                                    while,
                                    ['!=', w, 0],
                                    [
                                        '$x9',
                                        [n, [load, i64, ['i64->ptr', w], 120], em, [load, i64, ['i64->ptr', w], 24]],
                                        [
                                            'if',
                                            ['==', ['$x6', w, 112], 2],
                                            [
                                                '$x11',
                                                [
                                                    'or',
                                                    ['!=', ['and', em, rev], 0],
                                                    ['!=', ['and', rev, 24], 0],
                                                    ['and', ['!=', ['and', em, 1], 0], ['!=', ['and', rev, 8192], 0]]
                                                ],
                                                ['set!', taken, ['or', taken, em]],
                                                ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                                                ['$x3', ['i64->ptr', w], 48, rev, 0, wake],
                                                ['set!', wake, w]
                                            ]
                                        ],
                                        ['set!', w, n]
                                    ]
                                ],
                                ['call-void', "rt_acr_reactor_cache_edge_locked", sp, ['and', rev, -5], taken],
                                [
                                    'if',
                                    ['or', ['==', more, 0], ['!=', ['$x6', sp, 56], 0]],
                                    ['call-void', "rt_acr_uring_refresh_locked", r, sp, fd, more]
                                ]
                            ]
                        ]
                    ]
                ],
                ['set!', wake, [call, "rt_acr_upb_flush_dirty_locked", sb, r, wake]],
                ['$x12', ['$x6', r, 4328], ['set!', wake, [call, "rt_acr_udp_flush", sb, r, wake]]],
                [
                    '$x12',
                    more_count,
                    [progn, ['$x3', ['i64->ptr', r], 200, ['+', ['$x6', r, 200], more_count], 272, 1]]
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
                '$x9',
                [held, 0, wake, 0],
                ['call-void', "rt_acr_uring_kick", sb],
                [
                    while,
                    ['==', held, 0],
                    ['$x13', ['load-acq', i64, ['i64->ptr', sb], 48], [ret]],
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
                        '$x15',
                        ['and', ['!=', r, 0], ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0]],
                        wake,
                        [call, "rt_acr_uring_migrate_locked", sb, r, 0]
                    ]
                ],
                ['call-void', "rt_spin_unlock", sb],
                ['store-rel', i64, ['i64->ptr', sb], 88, 0],
                ['call-void', "rt_acr_upb_accept_release", sb],
                ['call-void', "rt_acr_reactor_wake_list", wake]
            ]
        ],
        [
            routine,
            "rt_acr_uring_bridge_locked",
            [['$x7', sb, r, wake0]],
            i64,
            [
                '$x9',
                [bridge, ['$x6', r, 176]],
                ['if', ['==', bridge, 1], [ret, wake0]],
                [
                    '$x8',
                    [
                        epfd,
                        [load, i64, ['i64->ptr', sb], 8],
                        buf,
                        ['ptr->i64', [alloca, 1024]],
                        wake,
                        wake0,
                        n,
                        ['$x13', bridge, 0, [call, "rt_acr_sys_epoll_pwait", epfd, buf, 64, 0, 0, 8]]
                    ],
                    [
                        'if',
                        ['>', n, 0],
                        [
                            'let-mv',
                            [[ready, i64], [info, i64]],
                            [call, "rt_acr_reactor_dispatch_locked", sb, buf, n, wake],
                            ['set!', wake, ready],
                            ['$x12', ['and', info, 1], ['call-void', "rt_acr_reactor_evfd_drain", sb]]
                        ]
                    ],
                    [
                        '$x12',
                        [call, "rt_acr_uring_put_locked", r, 6, epfd, [shl, 1, 32], 0],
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
            i64,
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
            i64,
            [ret, ['and', [zext, i64, ['load-acq', i32, ['i64->ptr', ['$x6', r, 168]], 0]], 6]]
        ]
    ].

%% Emit the GETEVENTS wait, the bounded spin and peer ring polling.
% local
xa_acr_reactor_uring_wait_routines() ->
    [
        [
            routine,
            "rt_acr_uring_wait",
            [['$x7', r, ns]],
            '->',
            nil,
            [attrs, noguard],
            [tailcall, "rt_acr_uring_submit_wait", r, 0, ns]
        ],
        [
            routine,
            "rt_acr_uring_submit_wait",
            [['$x7', r, n, ns]],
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
                        ['$x3', ts, 0, [sdiv, ns, 1000000000], 8, [urem, ns, 1000000000]],
                        ['$x3', arg, 0, 0, 8, 0, 16, ['ptr->i64', ts]],
                        ['set!', rc, [call, "rt_acr_uring_enter", r, n, 1, 9, ['ptr->i64', arg], 24]]
                    ],
                    ['set!', rc, [call, "rt_acr_uring_enter", r, n, ['if', ['==', ns, 0], 0, 1], 1, 0, 0]]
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
            "rt_acr_uring_handoff_locked",
            [[sb, i64]],
            i64,
            ['if', ['==', [load, i64, ['i64->ptr', sb], 64], 0], [ret, 0]],
            ['let', [[r, i64, [load, i64, ['i64->ptr', sb], 48]]], [ret, ['$x13', r, 0, ['$x6', r, 4112]]]]
        ],
        [
            routine,
            "rt_acr_uring_batch_wait_locked",
            [['$x7', sb, r, n, ns]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x3',
                ['i64->ptr', r],
                4160,
                ['+', ['$x6', r, 4160], 1],
                4168,
                ['+', ['$x6', r, 4168], n],
                4112,
                1
            ],
            ['call-void', "rt_spin_unlock", sb],
            [
                'call-void',
                "rt_acr_uring_submit_wait",
                r,
                n,
                ['if', ['or', ['<', ns, 0], ['>', ns, 1000000]], 1000000, ns]
            ],
            [
                '$x9',
                [left, [call, "rt_acr_uring_pending", r]],
                [
                    'if',
                    ['and', ['!=', left, 0], ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0]],
                    ['call-void', "rt_acr_uring_submit_wait", r, left, 0]
                ]
            ],
            ['call-void', "rt_spin_lock", sb],
            [
                '$x12',
                [call, "rt_acr_uring_pending", r],
                [
                    progn,
                    ['store-rel', i64, ['i64->ptr', r], 216, 1],
                    ['call-void', "rt_acr_p3_discard_sq", r],
                    [
                        'store-rel',
                        i32,
                        ['i64->ptr', ['$x6', r, 64]],
                        0,
                        ['load-acq', i32, ['i64->ptr', ['$x6', r, 56]], 0]
                    ]
                ]
            ],
            [store, i64, ['i64->ptr', r], 4112, 0]
        ],
        [
            routine,
            "rt_acr_uring_spin",
            [['$x7', r, ns]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['or', ['==', ['$x6', r, 272], 0], ['and', ['>=', ns, 0], ['<', ns, 50000]]], [ret]],
            [store, i64, ['i64->ptr', r], 272, 0],
            [
                'let',
                [
                    [ch, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 96]]],
                    [ct, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 104]]],
                    [sqf, ptr, ['i64->ptr', ['$x6', r, 168]]],
                    [i, i64, 0]
                ],
                [
                    while,
                    [
                        'and',
                        ['<', i, 8],
                        ['==', [load, i32, ch, 0], ['load-acq', i32, ct, 0]],
                        ['==', ['and', [zext, i64, ['load-acq', i32, sqf, 0]], 6], 0]
                    ],
                    ['spin-hint'],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_uring_peer_locked",
            [['$x7', sb, r]],
            i64,
            [
                '$x9',
                [wake, 0, raw, ['if', ['==', ['$x6', r, 176], 1], 0, 1]],
                [
                    '$x8',
                    [
                        whd,
                        ['+', sb, 24],
                        cursor,
                        ['$x6', r, 280],
                        w,
                        ['$x13', cursor, ['$x6', whd, 0], cursor],
                        pfds,
                        ['ptr->i64', [alloca, 512]],
                        waiters,
                        ['ptr->i64', [alloca, 512]],
                        ts,
                        ['ptr->i64', [alloca, 16]],
                        n,
                        0,
                        visited,
                        0
                    ],
                    [
                        while,
                        ['and', ['!=', w, 0], ['<', visited, 64]],
                        [
                            '$x9',
                            [kind, ['$x6', w, 112]],
                            [
                                'if',
                                [
                                    'or',
                                    ['==', kind, 2],
                                    ['==', kind, 6],
                                    [
                                        'and',
                                        ['==', kind, 8],
                                        ['!=', [call, "rt_acr_udp_peer_p", r, [load, i64, ['i64->ptr', w], 16]], 0]
                                    ]
                                ],
                                [
                                    '$x9',
                                    [off, [shl, n, 3], em, ['if', ['==', kind, 2], ['and', [load, i64, ['i64->ptr', w], 24], 65535], 1]],
                                    [store, i64, ['i64->ptr', waiters], off, w],
                                    [
                                        store,
                                        i64,
                                        ['i64->ptr', pfds],
                                        off,
                                        [
                                            '$x20',
                                            [load, i64, ['i64->ptr', w], 16],
                                            ['or', em, ['if', ['and', ['==', kind, 2], ['!=', ['and', em, 1], 0]], 8192, 0]],
                                            32
                                        ]
                                    ],
                                    ['set!', n, ['+', n, 1]]
                                ],
                                ['set!', raw, 1]
                            ]
                        ],
                        ['set!', w, ['$x6', w, 0]],
                        ['$x23', visited, 1]
                    ],
                    [store, i64, ['i64->ptr', r], 280, w],
                    ['$x3', ['i64->ptr', ts], 0, 0, 8, 0],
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
                                    '$x9',
                                    [rev, [zext, i64, [load, i16, ['i64->ptr', pfds], ['+', [shl, i, 3], 6]]]],
                                    [
                                        '$x12',
                                        rev,
                                        [
                                            '$x9',
                                            [ready, ['$x6', waiters, [shl, i, 3]]],
                                            ['call-void', "rt_acr_reactor_unlink_locked", whd, ready],
                                            ['call-void', "rt_acr_uring_writer_left_locked", sb, ready],
                                            [
                                                'if',
                                                ['==', ['$x6', ready, 112], 8],
                                                ['call-void', "rt_acr_udp_peer_fallback", sb, r, ['$x6', ready, 16], ['-', ['$x6', ready, 64], 1]]
                                            ],
                                            [
                                                '$x3',
                                                ['i64->ptr', ready],
                                                48,
                                                [
                                                    'if',
                                                    ['or', ['==', ['$x6', ready, 112], 6], ['==', ['$x6', ready, 112], 8]],
                                                    ['$x12', ['and', rev, 1], -1000, -9],
                                                    ['$x12', ['and', rev, 32], -9, rev]
                                                ],
                                                0,
                                                wake
                                            ],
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
                    '$x12',
                    raw,
                    [
                        '$x8',
                        [
                            buf,
                            ['ptr->i64', [alloca, 1024]],
                            n,
                            [call, "rt_acr_sys_epoll_pwait", [load, i64, ['i64->ptr', sb], 8], buf, 64, 0, 0, 8]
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
        ]
    ].

%% Emit hit-adaptive zero-syscall micro-recheck for active green actors parking on an inline io_uring shard.
% local
xa_acr_reactor_uring_repoll_routines() ->
    [
        [
            routine,
            "rt_acr_uring_repoll",
            [['$x7', w, r, self_act]],
            i64,
            [
                '$x8',
                [stc, [load, i64, ['i64->ptr', w], 48], bud, ['$x6', ['+', stc, 128088], 0]],
                [
                    'if',
                    ['<=', bud, 0],
                    [
                        '$x9',
                        [pc, ['+', ['$x6', ['+', stc, 128096], 0], 1]],
                        [store, i64, ['i64->ptr', ['+', stc, 128096]], 0, pc],
                        ['$x12', ['and', pc, 15], [ret, 0]],
                        ['set!', bud, 2]
                    ]
                ],
                [
                    'let',
                    [
                        [ch, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 96]]],
                        [ct, ptr, ['i64->ptr', [load, i64, ['i64->ptr', r], 104]]],
                        [sqf, ptr, ['i64->ptr', ['$x6', r, 168]]],
                        [round, i64, 0]
                    ],
                    [
                        while,
                        ['<', round, bud],
                        [
                            impl,
                            [
                                'acr-lib',
                                ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_lib_stopping"]], 0], 0], [ret, 0]]
                            ]
                        ],
                        [
                            'let',
                            [[s, i64, 0]],
                            [
                                while,
                                ['<', s, 24],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['!=', ['load-acq', i64, ['i64->ptr', w], 8], 0],
                                        ['!=', ['load-acq', i64, ['i64->ptr', w], 80], 0],
                                        ['!=', ['load-acq', i64, ['i64->ptr', ['+', stc, 130304]], 0], 0],
                                        [
                                            '>',
                                            [load, i64, ['i64->ptr', ['+', stc, 128064]], 0],
                                            [load, i64, ['i64->ptr', ['+', stc, 128072]], 0]
                                        ],
                                        ['!=', ['load-acq', i64, ['i64->ptr', self_act], 216], 0],
                                        ['==', ['load-acq', i64, ['i64->ptr', self_act], 192], 2]
                                    ],
                                    [ret, 0]
                                ],
                                [
                                    '$x9',
                                    [
                                        cqr,
                                        ['if', ['!=', [load, i32, ch, 0], ['load-acq', i32, ct, 0]], 1, 0],
                                        ne,
                                        ['and', [zext, i64, ['load-acq', i32, sqf, 0]], 6]
                                    ],
                                    [
                                        '$x11',
                                        ['or', ['!=', cqr, 0], ['!=', ne, 0]],
                                        [store, i64, ['i64->ptr', ['+', stc, 128088]], 0, ['if', ['<', bud, 3], ['+', bud, 1], 3]],
                                        ['$x13', cqr, ['call-void', "rt_acr_uring_wait", r, 0]],
                                        [ret, 1]
                                    ]
                                ],
                                ['spin-hint'],
                                ['spin-hint'],
                                ['spin-hint'],
                                ['spin-hint'],
                                ['set!', s, ['+', s, 1]]
                            ]
                        ],
                        ['$x23', round, 1]
                    ]
                ],
                [store, i64, ['i64->ptr', ['+', stc, 128088]], 0, 0],
                [ret, 0]
            ]
        ]
    ].

%% Emit the worker inline poll, cancel slots, SQE fill and waiter token lookup.
% local
xa_acr_reactor_uring_inline_routines() ->
    [
        [
            routine,
            "rt_acr_uring_inline_poll",
            [['$x7', sb, r, ns, own]],
            i64,
            [
                '$x9',
                [wake, 0, may_wait, ns, pass, 0],
                [
                    '$x11',
                    [
                        'and',
                        ['!=', own, 0],
                        ['==', ['$x6', r, 176], 1],
                        ['==', ['load-acq', i64, ['i64->ptr', r], 392], 0],
                        ['==', ['load-acq', i64, ['i64->ptr', r], 312], 0],
                        ['or', ['==', ns, 0], ['==', ['load-acq', i64, ['i64->ptr', r], 4200], 0]],
                        ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                        ['==', ['load-acq', i32, ['i64->ptr', ['$x6', r, 136]], 0], [trunc, i32, 0]],
                        ['==', [call, "rt_acr_uring_cq_ready", r], 0]
                    ],
                    ['if', ['!=', ns, 0], ['call-void', "rt_acr_uring_spin", r, ns]],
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
                        ['==', [call, "rt_acr_uring_cq_ready", r], 0],
                        ['if', ['!=', ns, 0], ['call-void', "rt_acr_uring_wait", r, ns], [ret, 0]]
                    ],
                    [
                        '$x14',
                        [
                            'and',
                            ['==', [call, "rt_acr_uring_cq_ready", r], 0],
                            ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                            ['==', ['load-acq', i32, ['i64->ptr', ['$x6', r, 136]], 0], [trunc, i32, 0]]
                        ],
                        0
                    ],
                    ['set!', may_wait, 0]
                ],
                [
                    while,
                    ['<', pass, 2],
                    ['call-void', "rt_spin_lock", sb],
                    [
                        '$x15',
                        ['!=', [call, "rt_acr_uring_cq_ready", r], 0],
                        wake,
                        [call, "rt_acr_uring_harvest_locked", sb, r, wake]
                    ],
                    [
                        'if',
                        ['and', ['!=', own, 0], ['!=', may_wait, 0], ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0]],
                        ['call-void', "rt_acr_upb_accept_idle_locked", sb, r]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['!=', own, 0],
                            ['!=', pass, 0],
                            ['!=', ['$x6', r, 4184], 0],
                            ['!=', [load, i64, ['i64->ptr', r], 392], 0]
                        ],
                        [call, "rt_acr_uring_submit_locked", sb, r]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['!=', own, 0],
                            ['==', pass, 0],
                            ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                            ['>=', ['$x6', r, 160], 0],
                            ['!=', [call, "rt_acr_uring_enable_locked", r], 0]
                        ],
                        [
                            '$x8',
                            [bridge, ['$x6', r, 176], queued, [load, i64, ['i64->ptr', r], 392]],
                            ['$x15', ['==', bridge, 2], may_wait, 0],
                            ['$x15', ['!=', bridge, 1], wake, [call, "rt_acr_uring_bridge_locked", sb, r, wake]],
                            [
                                'if',
                                ['or', ['!=', queued, 0], ['!=', bridge, 1], ['!=', ['$x6', r, 312], 0]],
                                [call, "rt_acr_uring_poll_submit_locked", sb, r]
                            ],
                            [
                                '$x9',
                                [n, [call, "rt_acr_uring_pending", r]],
                                [
                                    '$x11',
                                    ['and', ['!=', n, 0], ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0]],
                                    ['call-void', "rt_acr_uring_batch_wait_locked", sb, r, n, ['$x13', wake, may_wait, 0]],
                                    ['$x10', may_wait, 0, pass, 1]
                                ]
                            ],
                            [
                                '$x11',
                                [
                                    'and',
                                    ['!=', [call, "rt_acr_uring_cq_ready", r], 0],
                                    ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0]
                                ],
                                ['set!', wake, [call, "rt_acr_uring_harvest_locked", sb, r, wake]],
                                ['$x15', ['==', ['$x6', r, 176], 2], may_wait, 0],
                                [
                                    'if',
                                    ['!=', ['load-acq', i64, ['i64->ptr', r], 392], 0],
                                    [call, "rt_acr_uring_submit_locked", sb, r]
                                ],
                                ['$x15', ['!=', ['load-acq', i64, ['i64->ptr', r], 392], 0], may_wait, 0]
                            ]
                        ]
                    ],
                    [
                        '$x11',
                        [
                            'or',
                            ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0],
                            ['<', ['$x6', r, 160], 0],
                            ['!=', ['load-acq', i32, ['i64->ptr', ['$x6', r, 136]], 0], [trunc, i32, 0]]
                        ],
                        ['set!', wake, [call, "rt_acr_uring_migrate_locked", sb, r, wake]],
                        ['call-void', "rt_spin_unlock", sb],
                        [ret, wake]
                    ],
                    [
                        '$x15',
                        ['and', ['==', own, 0], ['==', wake, 0], ['>', [load, i64, ['i64->ptr', sb], 32], 0]],
                        wake,
                        [call, "rt_acr_uring_peer_locked", sb, r]
                    ],
                    ['call-void', "rt_spin_unlock", sb],
                    [
                        'if',
                        [
                            'or',
                            ['==', own, 0],
                            ['!=', pass, 0],
                            ['and', ['!=', wake, 0], ['==', [call, "rt_acr_uring_needs_enter", r], 0]]
                        ],
                        [ret, wake]
                    ],
                    ['$x12', wake, ['set!', may_wait, 0]],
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
                        '$x13',
                        [call, "rt_acr_uring_cq_ready", r],
                        ['$x12', may_wait, ['call-void', "rt_acr_uring_wait", r, may_wait], [ret, wake]]
                    ],
                    ['set!', pass, 1]
                ],
                [ret, wake]
            ]
        ]
    ].

%% Emit cancel slot lookup, SQE encoding and waiter token allocation.
% local
xa_acr_reactor_uring_token_routines() ->
    [
        [
            routine,
            "rt_acr_uring_cancel_slot",
            [['$x7', r, id]],
            i64,
            [
                '$x9',
                [slot, ['+', r, 144]],
                [
                    while,
                    ['!=', [load, i64, ['i64->ptr', slot], 0], 0],
                    [
                        '$x9',
                        [w, [load, i64, ['i64->ptr', slot], 0]],
                        ['$x14', ['==', ['$x6', w, 104], id], slot],
                        ['set!', slot, w]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_uring_cancel_done",
            [['$x7', slot, clear, wake]],
            i64,
            [
                '$x8',
                [
                    w,
                    [load, i64, ['i64->ptr', slot], 0],
                    state,
                    ['and', [load, i64, ['i64->ptr', w], 72], ['xor', clear, -1]]
                ],
                [store, i64, ['i64->ptr', w], 72, state],
                ['$x12', state, [ret, wake]],
                [store, i64, ['i64->ptr', slot], 0, ['$x6', w, 0]],
                [store, i64, ['i64->ptr', w], 0, wake],
                [ret, w]
            ]
        ],
        [
            routine,
            "rt_acr_uring_sqe",
            [['$x7', r, tail, op, fd, arg, id]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [slot, i64, ['and', tail, ['$x6', r, 80]]],
                    [p, ptr, ['i64->ptr', ['+', ['$x6', r, 24], [shl, slot, 6]]]],
                    [arr, ptr, ['i64->ptr', ['+', ['$x6', r, 72], [shl, slot, 2]]]]
                ],
                [
                    '$x3',
                    p,
                    0,
                    ['$x20', ['if', ['==', op, 13], ['$x20', op, arg, 16], op], fd, 32],
                    8,
                    0,
                    16,
                    ['if', ['or', ['==', op, 7], ['==', op, 14]], arg, 0],
                    24,
                    ['if', ['==', op, 13], [shl, 526336, 32], ['if', ['==', op, 6], arg, 0]],
                    32,
                    id,
                    40,
                    0,
                    48,
                    0,
                    56,
                    0
                ],
                [store, i32, arr, 0, [trunc, i32, slot]]
            ]
        ],
        [
            routine,
            "rt_acr_uring_find_locked",
            [['$x7', whd, id]],
            i64,
            [
                '$x9',
                [fd, ['-', ['and', id, 4294967295], 1]],
                ['if', ['!=', [call, "rt_acr_reactor_shard_ptr", fd], ['-', whd, 24]], [ret, 0]],
                [
                    'let-mv',
                    [[c0, i64], [noff, i64]],
                    [call, "rt_acr_reactor_fd_iter", whd, fd],
                    [
                        '$x9',
                        [w, c0],
                        [
                            while,
                            ['!=', w, 0],
                            ['$x14', ['==', ['$x6', w, 104], id], w],
                            ['set!', w, ['$x6', ['+', w, noff], 0]]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_uring_token_locked",
            [['$x7', sb, r, fd]],
            i64,
            [
                '$x9',
                [gen, ['$x6', r, 128]],
                [
                    while,
                    ['==', 1, 1],
                    ['set!', gen, ['+', gen, 1]],
                    ['$x11', ['>', gen, 2147483646], ['set!', gen, 1], [store, i64, ['i64->ptr', r], 152, 1]],
                    [
                        '$x9',
                        [token, ['$x28', gen, 32, ['+', fd, 1]]],
                        [
                            '$x11',
                            [
                                'or',
                                ['==', ['$x6', r, 152], 0],
                                [
                                    'and',
                                    ['==', [call, "rt_acr_uring_find_locked", ['+', sb, 24], token], 0],
                                    ['==', [call, "rt_acr_uring_cancel_slot", r, ['xor', token, -1]], 0]
                                ]
                            ],
                            [store, i64, ['i64->ptr', r], 128, gen],
                            [ret, token]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ]
    ].

%% Emit deferred relative-timeout arming and shard deadline expiry under the shard lock.
% local
xa_acr_reactor_expire_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_arm_rel_locked",
            [['$x7', sb, now, wake0]],
            i64,
            ['store-rel', i64, ['i64->ptr', sb], 80, ['and', [load, i64, ['i64->ptr', sb], 80], -3]],
            [
                '$x9',
                [whd, ['+', sb, 24], cur, ['$x6', ['+', sb, 24], 0], wake, wake0],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        '$x9',
                        [nxt, [load, i64, ['i64->ptr', cur], 0], tns, [load, i64, ['i64->ptr', cur], 144]],
                        [
                            'if',
                            ['and', ['!=', tns, 0], ['==', [load, i64, ['i64->ptr', cur], 88], 0]],
                            [
                                'if',
                                ['<', now, 4611686018427387904],
                                [
                                    progn,
                                    ['$x3', ['i64->ptr', cur], 32, ['+', now, tns], 144, 0],
                                    [
                                        '$x11',
                                        ['<', [call, "rt_acr_reactor_heap_push", sb, cur], 0],
                                        ['call-void', "rt_acr_reactor_unlink_locked", whd, cur],
                                        ['if', ['==', ['$x6', cur, 112], 2], ['call-void', "rt_acr_uring_writer_left_locked", sb, cur]],
                                        ['$x3', ['i64->ptr', cur], 48, 0, 0, wake],
                                        ['set!', wake, cur]
                                    ]
                                ],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', cur], 144, 0],
                                    ['call-void', "rt_acr_reactor_unlink_locked", whd, cur],
                                    ['if', ['==', ['$x6', cur, 112], 2], ['call-void', "rt_acr_uring_writer_left_locked", sb, cur]],
                                    ['$x3', ['i64->ptr', cur], 48, 0, 0, wake],
                                    ['set!', wake, cur]
                                ]
                            ]
                        ],
                        ['set!', cur, nxt]
                    ]
                ],
                [ret, wake]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_expire_locked",
            [['$x7', sb, now, wake0]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                '$x8',
                [
                    hint,
                    ['if', ['==', [load, i64, ['i64->ptr', sb], 64], 0], 32, 40],
                    whd,
                    ['+', sb, 24],
                    wake,
                    [
                        'if',
                        [
                            'and',
                            ['!=', [load, i64, ['i64->ptr', sb], 64], 0],
                            ['!=', ['and', [load, i64, ['i64->ptr', sb], 80], 2], 0]
                        ],
                        [call, "rt_acr_reactor_arm_rel_locked", sb, now, wake0],
                        wake0
                    ],
                    hp,
                    [load, i64, ['i64->ptr', sb], 96],
                    cnt,
                    0
                ],
                [
                    while,
                    ['>', ['$x6', sb, 104], 0],
                    ['if', ['or', ['>=', cnt, 256], ['>', [load, i64, ['i64->ptr', hp], 0], now]], [break]],
                    [
                        '$x9',
                        [w, ['$x6', hp, 8]],
                        [
                            'if',
                            ['and', ['!=', [load, i64, ['i64->ptr', w], 144], 0], ['<', now, 4611686018427387904]],
                            [
                                '$x9',
                                [adl, ['+', now, [load, i64, ['i64->ptr', w], 144]]],
                                ['$x3', ['i64->ptr', w], 32, adl, 144, 0],
                                ['call-void', "rt_acr_reactor_heap_down", hp, ['$x6', sb, 104], 0, adl, w],
                                ['set!', cnt, ['+', cnt, 1]],
                                [continue]
                            ]
                        ],
                        ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                        ['if', ['==', ['$x6', w, 112], 2], ['call-void', "rt_acr_uring_writer_left_locked", sb, w]],
                        [
                            'if',
                            ['==', ['$x6', w, 112], 8],
                            ['call-void', "rt_acr_udp_wait_cancelled", sb, [load, i64, ['i64->ptr', w], 16]]
                        ],
                        [
                            '$x12',
                            ['and', ['$x6', w, 112], 1],
                            ['call-void', "rt_acr_uring_cancel_locked", sb, w, 0],
                            [
                                '$x9',
                                [fd, [load, i64, ['i64->ptr', w], 16]],
                                [
                                    'if',
                                    ['and', ['==', ['$x6', w, 112], 0], ['==', [call, "rt_acr_reactor_fd_et_locked", fd], 0]],
                                    ['call-void', "rt_acr_reactor_rearm_or_del_locked", whd, [load, i64, ['i64->ptr', sb], 8], fd]
                                ],
                                ['$x3', ['i64->ptr', w], 48, 0, 0, wake],
                                ['set!', wake, w]
                            ]
                        ]
                    ],
                    ['set!', cnt, ['+', cnt, 1]]
                ],
                [
                    '$x9',
                    [next, ['if', ['>', ['$x6', sb, 104], 0], [load, i64, ['i64->ptr', hp], 0], 0]],
                    ['store-rel', i64, ['i64->ptr', ['+', sb, hint]], 0, next],
                    [ret, next, wake]
                ]
            ]
        ]
    ].

%% Emit SQ staging of parked waiters and ring failure fallback under the shard lock.
% local
xa_acr_reactor_uring_stage_routines() ->
    [
        [
            routine,
            "rt_acr_uring_stage_locked",
            [['$x7', sb, r, tail0, arm, wake0]],
            '->',
            [i64, i64, i64],
            [attrs, noguard],
            [
                '$x9',
                [tail, tail0, wake, wake0, left, ['$x6', r, 88]],
                [
                    '$x12',
                    arm,
                    [
                        progn,
                        ['call-void', "rt_acr_uring_sqe", r, tail, 6, [load, i64, ['i64->ptr', sb], 8], [shl, 1, 32], 0],
                        ['$x23', tail, 1],
                        ['set!', left, ['-', left, 1]]
                    ]
                ],
                [
                    while,
                    ['>', left, 0],
                    [
                        '$x9',
                        [w, [load, i64, ['i64->ptr', sb], 48]],
                        ['if', ['==', w, 0], [break]],
                        [
                            '$x8',
                            [n, ['$x6', w, 96], id, ['$x6', w, 104]],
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
                                        '$x9',
                                        [slot, [call, "rt_acr_uring_cancel_slot", r, id]],
                                        [
                                            '$x13',
                                            ['and', [load, i64, ['i64->ptr', w], 72], 1],
                                            ['set!', wake, [call, "rt_acr_uring_cancel_done", slot, 6, wake]],
                                            [
                                                progn,
                                                ['call-void', "rt_acr_uring_sqe", r, tail, 7, -1, ['xor', id, -1], id],
                                                ['$x23', tail, 1],
                                                ['set!', left, ['-', left, 1]],
                                                ['set!', wake, [call, "rt_acr_uring_cancel_done", slot, 4, wake]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    '$x8',
                                    [
                                        fd,
                                        [load, i64, ['i64->ptr', w], 16],
                                        token,
                                        [call, "rt_acr_uring_token_locked", sb, r, fd],
                                        inject,
                                        ['$x6', r, 160]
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
                                    ['$x23', tail, 1],
                                    ['set!', left, ['-', left, 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['store-rel', i32, ['i64->ptr', ['$x6', r, 64]], 0, [trunc, i32, tail]],
                [ret, ['-', tail, tail0], wake, ['$x13', [load, i64, ['i64->ptr', sb], 48], 0, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_uring_fail",
            [['$x7', sb, r]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [whd, ['+', sb, 24], wake, 0],
                ['call-void', "rt_spin_lock", sb],
                [
                    '$x9',
                    [w, [load, i64, ['i64->ptr', sb], 48]],
                    [
                        while,
                        ['!=', w, 0],
                        [
                            '$x9',
                            [n, ['$x6', w, 96]],
                            ['$x11', ['==', ['$x6', w, 104], -1], [store, i64, ['i64->ptr', w], 0, wake], ['set!', wake, w]],
                            ['set!', w, n]
                        ]
                    ]
                ],
                [
                    '$x9',
                    [w, ['$x6', r, 144]],
                    [
                        while,
                        ['!=', w, 0],
                        ['$x9', [n, ['$x6', w, 0]], [store, i64, ['i64->ptr', w], 0, wake], ['$x10', wake, w, w, n]]
                    ]
                ],
                ['call-void', "rt_acr_uring_dispose", r],
                ['$x3', ['i64->ptr', sb], 48, 0, 56, 0],
                [
                    '$x9',
                    [w, ['$x6', whd, 0]],
                    [
                        while,
                        ['!=', w, 0],
                        [
                            '$x9',
                            [n, ['$x6', w, 0]],
                            [
                                '$x12',
                                ['$x6', w, 112],
                                [
                                    progn,
                                    ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                                    [store, i64, ['i64->ptr', w], 112, 0],
                                    [
                                        '$x9',
                                        [rc, [call, "rt_acr_reactor_epoll_link_locked", sb, w, 1]],
                                        [
                                            '$x12',
                                            rc,
                                            [progn, ['$x3', ['i64->ptr', w], 48, rc, 0, wake], ['set!', wake, w]],
                                            ['$x12', [load, i64, ['i64->ptr', w], 32], [call, "rt_acr_reactor_heap_push", sb, w]]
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
                    ['$x13', ['$x6', sb, 104], 0, ['$x6', [load, i64, ['i64->ptr', sb], 96], 0]]
                ],
                ['store-rel', i64, ['i64->ptr', sb], 40, 0],
                ['call-void', "rt_spin_unlock", sb],
                ['call-void', "rt_acr_reactor_wake_list", wake]
            ]
        ]
    ].

%% Emit the dedicated oneshot ring reactor thread loop.
% local
xa_acr_reactor_uring_entry_routines() ->
    [[routine, "rt_acr_uring_entry", [[sb, i64]], '->', nil, [attrs, noguard], ['$x8', [
        r,
        ['$x6', sb, 40],
        fd,
        ['$x6', r, 0],
        epfd,
        [load, i64, ['i64->ptr', sb], 8],
        whd,
        ['+', sb, 24],
        sh,
        ['$x6', r, 56],
        st,
        ['$x6', r, 64],
        ch,
        [load, i64, ['i64->ptr', r], 96],
        ct,
        [load, i64, ['i64->ptr', r], 104],
        cq,
        ['$x6', r, 112],
        cm,
        ['$x6', r, 120],
        overflow,
        ['$x6', r, 136],
        evbuf,
        ['ptr->i64', [alloca, 1024]],
        arg,
        ['ptr->i64', [alloca, 24]],
        ts,
        ['ptr->i64', [alloca, 16]],
        retry_ts,
        ['ptr->i64', [alloca, 16]],
        arm,
        1,
        retries,
        0,
        failed,
        0
    ], ['$x3', ['i64->ptr', retry_ts], 0, 0, 8, 1000000], ['$x3', ['i64->ptr', arg], 0, 0, 8, 0, 16, ts], [
        while,
        ['==', failed, 0],
        [
            '$x9',
            [wake, 0, submit, 0, more, 0, next, 0],
            ['call-void', "rt_spin_lock", sb],
            ['if', ['!=', ['load-acq', i32, ['i64->ptr', overflow], 0], [trunc, i32, 0]], ['set!', failed, 1]],
            [
                '$x9',
                [h, ['$x29', ['i64->ptr', ch], 0], t0, [zext, i64, ['load-acq', i32, ['i64->ptr', ct], 0]]],
                ['$x15', ['!=', h, t0], retries, 0],
                [
                    while,
                    ['and', ['==', failed, 0], ['!=', h, t0]],
                    [
                        'let*',
                        [
                            [p, ptr, ['i64->ptr', ['+', cq, [shl, ['and', h, cm], 4]]]],
                            ['$x2', id, [load, i64, p, 0], res, [sext, i64, [load, i32, p, 8]]]
                        ],
                        [
                            '$x13',
                            id,
                            [
                                'if',
                                ['<', res, 0],
                                ['set!', failed, 1],
                                [
                                    '$x9',
                                    [n, [call, "rt_acr_sys_epoll_pwait", epfd, evbuf, 64, 0, 0, 8]],
                                    [
                                        'if',
                                        ['>', n, 0],
                                        [
                                            'let-mv',
                                            [[ready, i64], [info, i64]],
                                            [call, "rt_acr_reactor_dispatch_locked", sb, evbuf, n, wake],
                                            ['set!', wake, ready],
                                            ['$x12', ['and', info, 1], ['call-void', "rt_acr_reactor_evfd_drain", sb]]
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
                                        '$x9',
                                        [slot, [call, "rt_acr_uring_cancel_slot", r, id]],
                                        ['$x15', ['!=', slot, 0], wake, [call, "rt_acr_uring_cancel_done", slot, 2, wake]]
                                    ]
                                ],
                                [
                                    '$x9',
                                    [w, [call, "rt_acr_uring_find_locked", whd, id]],
                                    [
                                        '$x12',
                                        w,
                                        [
                                            'if',
                                            ['<', res, 0],
                                            ['set!', failed, 1],
                                            [
                                                progn,
                                                ['call-void', "rt_acr_reactor_unlink_locked", whd, w],
                                                ['$x3', ['i64->ptr', w], 48, res, 0, wake],
                                                ['set!', wake, w]
                                            ]
                                        ],
                                        [
                                            '$x9',
                                            [slot, [call, "rt_acr_uring_cancel_slot", r, ['xor', id, -1]]],
                                            ['$x15', ['!=', slot, 0], wake, [call, "rt_acr_uring_cancel_done", slot, 1, wake]]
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
                '$x13',
                failed,
                [
                    progn,
                    [
                        '$x12',
                        [load, i64, ['i64->ptr', sb], 32],
                        [
                            '$x8',
                            [now, [call, "rt_acr_now_ns"], sample, ['if', ['<', now, 0], 9223372036854775807, now]],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let-mv',
                                    [[deadline, i64], [ready, i64]],
                                    [call, "rt_acr_reactor_expire_locked", sb, sample, wake],
                                    ['$x10', next, deadline, wake, ready]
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
                        '$x9',
                        [tail, ['$x29', ['i64->ptr', st], 0], head, [zext, i64, ['load-acq', i32, ['i64->ptr', sh], 0]]],
                        [
                            'if',
                            ['==', head, tail],
                            [
                                'if',
                                ['<', ['$x6', r, 160], 0],
                                ['set!', failed, 1],
                                [
                                    'let-mv',
                                    [[count, i64], [ready, i64], [backlog, i64]],
                                    [call, "rt_acr_uring_stage_locked", sb, r, tail, arm, wake],
                                    ['$x10', submit, count, wake, ready, more, ['if', ['<', ['$x6', r, 160], 0], 1, backlog], arm, 0]
                                ]
                            ],
                            [progn, ['$x10', submit, ['and', ['-', tail, head], 4294967295], more, 1]]
                        ]
                    ]
                ]
            ],
            ['call-void', "rt_spin_unlock", sb],
            ['call-void', "rt_acr_reactor_wake_list", wake],
            [
                '$x13',
                failed,
                [
                    '$x9',
                    [flags, 1, ap, 0, alen, 0, minc, ['if', ['==', more, 0], 1, 0]],
                    [
                        'if',
                        ['and', ['!=', minc, 0], ['!=', next, 0]],
                        [
                            '$x9',
                            [ns, ['-', next, [call, "rt_acr_now_ns"]]],
                            [
                                'if',
                                ['<=', ns, 0],
                                ['set!', minc, 0],
                                [
                                    progn,
                                    ['$x3', ['i64->ptr', ts], 0, [sdiv, ns, 1000000000], 8, [urem, ns, 1000000000]],
                                    ['$x10', flags, 9, ap, arg, alen, 24]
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
                            ['==', ['and', [zext, i64, ['load-acq', i32, ['i64->ptr', ['$x6', r, 168]], 0]], 6], 0]
                        ],
                        [continue]
                    ],
                    [
                        '$x9',
                        [rc, [call, "rt_acr_sys_io_uring_enter", fd, submit, minc, flags, ap, alen]],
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
    ], ['call-void', "rt_acr_uring_fail", sb, r], [tailcall, "rt_acr_reactor_entry", sb]]]].

%% Return the optional ring backends: dedicated oneshot or worker-integrated multishot.
%% Inline ring metadata: +168 SQ flags pointer, +176 bridge (0 new, 1 armed, 2 ready), +184 watch list,
%% +192/+200/+208 ADD/MORE/forget counters, +216 retirement requested, +224 queue tail block,
%% +232 enabled, +240 setup flags, +248 foreign forgets, +256 undrained cancels, +264 live kernel polls,
%% +272 spin credit, +288/+296 cancel tickets taken/drained, +304 stalled-owner mark (drained ticket + 1),
%% +312 close drain requested, +320..+376 and +4064..+4088 completion I/O (src/xa_acr_uring_pbuf.aln),
%% +384 first queue block (229 entries, ending at +4064).
xa_acr_reactor_uring_routines() ->
    xa_air_rt_w1n_expand_list(
        xa_acr_reactor_concat(
            [
                xa_acr_reactor_uring_setup_routines(),
                xa_acr_reactor_uring_queue_routines(),
                xa_acr_reactor_uring_submit_routines(),
                xa_acr_reactor_uring_watch_routines(),
                xa_acr_reactor_uring_harvest_routines(),
                xa_acr_reactor_uring_wait_routines(),
                xa_acr_reactor_uring_repoll_routines(),
                xa_acr_reactor_uring_inline_routines(),
                xa_acr_reactor_uring_token_routines(),
                xa_acr_reactor_expire_routines(),
                xa_acr_reactor_uring_stage_routines(),
                xa_acr_reactor_uring_entry_routines()
            ]
        ),
        nil,
        xa_air_rt_w1n_stmpl(),
        nil
    ).

%% Return the close-release routines: a ring owner's multishot poll pins its socket until that owner runs the cancel.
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
                        [progn, ['set!', now, [call, "rt_acr_now_ns"]], ['if', ['==', t0, 0], ['set!', t0, now]]]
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

