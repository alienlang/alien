% [Alien pure view (erlang) | 22 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_reactor_core_routines/0, xa_acr_reactor_wait_routines/0, xa_acr_reactor_signal_routines/0]).

%% Emit the monotonic clock, shard and per-fd record lookups, home locking and re-homing.
% local
xa_acr_reactor_core_shard_routines() ->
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
                [[now, i64, [call, "rt_acr_now_ns"]]],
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
            i64,
            [
                '$x9',
                [hp, [call, "rt_acr_reactor_fdsh_ptr", fd]],
                [
                    '$x12',
                    hp,
                    [
                        '$x9',
                        [h, ['and', ['load-acq', i64, ['i64->ptr', hp], 0], 65535]],
                        [
                            '$x14',
                            ['>', h, 0],
                            [
                                '+',
                                ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0],
                                [shl, ['-', h, 1], 7]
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
            i64,
            [
                '$x8',
                [
                    ns,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nshards"]], 0],
                    base,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_shard_base"]], 0]
                ],
                ['if', ['or', ['<=', ns, 0], ['==', base, 0]], [ret, 0]],
                [
                    '$x8',
                    [
                        mask,
                        ['-', ns, 1],
                        nfd,
                        ['if', ['<', fd, 0], 0, fd],
                        idx,
                        ['$x13', ['and', ns, mask], ['and', nfd, mask], [urem, nfd, ns]]
                    ],
                    [ret, ['+', base, [shl, idx, 7]]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_fdsh_ptr",
            [[fd, i64]],
            i64,
            ['if', ['or', ['<', fd, 0], ['>=', fd, 1048576]], [ret, 0]],
            [
                '$x9',
                [tbl, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [ret, ['$x40', tbl, 16, [shl, fd, 6]]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_lock_home",
            [[fd, i64]],
            i64,
            [
                '$x9',
                [hp, [call, "rt_acr_reactor_fdsh_ptr", fd]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [sp, [call, "rt_acr_reactor_shard_ptr", fd]],
                        ['call-void', "rt_spin_lock", sp],
                        [
                            '$x14',
                            [
                                'and',
                                ['==', [call, "rt_acr_reactor_shard_ptr", fd], sp],
                                ['or', ['!=', ['$x6', sp, 64], 0], ['!=', [call, "rt_acr_reactor_claim_fallback", hp], 0]]
                            ],
                            sp
                        ],
                        ['call-void', "rt_spin_unlock", sp]
                    ]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_reactor_claim_fallback",
            [[hp, i64]],
            i64,
            ['$x13', hp, [ret, 1]],
            [
                '$x9',
                [cell, ['load-acq', i64, ['i64->ptr', hp], 0]],
                ['$x12', cell, [ret, ['$x13', ['and', cell, 65535], 1, 0]]]
            ],
            [
                'let-mv',
                [['_seen', i64], [ok, b1]],
                [cas, i64, ['i64->ptr', hp], 0, 0, 16777216],
                [ret, ['if', ok, 1, 0]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_rehome",
            [['$x7', sp, fd, hp, cell, want, local_p]],
            i64,
            [
                '$x9',
                [base, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]],
                [
                    'if',
                    [
                        'or',
                        ['==', base, 0],
                        ['>', want, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]
                    ],
                    [ret, 0]
                ],
                ['$x14', ['and', ['==', ['$x6', sp, 64], 0], ['!=', ['$x6', sp, 40], 0]], 0],
                ['$x12', ['$x6', [call, "rt_acr_reactor_fdwt_ptr", fd], 0], [ret, 0]],
                ['$x12', [call, "rt_acr_uring_handoff_locked", sp], [ret, 0]],
                ['$x12', [call, "rt_acr_upb_pinned", sp, fd], [ret, 0]],
                [
                    '$x8',
                    [
                        stp,
                        [call, "rt_acr_reactor_fdst_ptr", fd],
                        wt,
                        ['$x6', stp, 24],
                        st,
                        ['$x29', ['i64->ptr', stp], 0],
                        r,
                        ['$x13', ['$x6', sp, 64], 0, ['$x6', sp, 48]],
                        nsb,
                        [
                            'if',
                            ['==', want, 0],
                            [call, "rt_acr_reactor_default_shard", fd],
                            ['+', base, [shl, ['-', want, 1], 7]]
                        ]
                    ],
                    [
                        '$x11',
                        ['and', ['!=', wt, 0], ['!=', want, 0]],
                        [
                            '$x13',
                            ['and', cell, 16711680],
                            [progn, ['store-rel', i64, ['i64->ptr', hp], 0, ['+', cell, 65536]], [ret, 0]]
                        ],
                        [
                            '$x14',
                            [
                                'and',
                                ['!=', ['$x6', sp, 64], 0],
                                ['>', ['load-acq', i64, ['i64->ptr', nsb], 32], ['+', [load, i64, ['i64->ptr', sp], 32], 1]]
                            ],
                            0
                        ]
                    ],
                    ['if', ['and', ['!=', wt, 0], ['!=', [call, "rt_acr_uring_forget_locked", sp, fd], 0]], [ret, 3]],
                    [
                        '$x11',
                        ['or', ['!=', wt, 0], ['and', ['!=', r, 0], ['==', ['and', st, 128], 0]]],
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
                                    ['if', ['and', ['!=', r, 0], ['!=', ['$x6', r, 296], ['$x6', r, 288]]], 32, 0]
                                ]
                            ]
                        ],
                        ['store-rel', i32, ['i64->ptr', stp], 4, [trunc, i32, ['+', ['$x29', ['i64->ptr', stp], 4], 1]]]
                    ],
                    [
                        '$x12',
                        wt,
                        [progn, ['store-rel', i64, ['i64->ptr', hp], 0, ['if', ['==', want, 0], 16777216, want]], [ret, 1]]
                    ],
                    [
                        '$x13',
                        ['and', st, 128],
                        [
                            '$x9',
                            [nws, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]],
                            [
                                '$x11',
                                ['or', ['==', want, 0], ['<=', nws, 1], ['!=', local_p, 0]],
                                ['store-rel', i64, ['i64->ptr', hp], 0, ['if', ['==', want, 0], 16777216, want]],
                                [ret, 1]
                            ],
                            ['$x12', ['$x6', sp, 64], [ret, 0]],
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
                        '$x12',
                        want,
                        [
                            progn,
                            [
                                '$x11',
                                ['<', ['and', cell, 16711680], 196608],
                                ['store-rel', i64, ['i64->ptr', hp], 0, ['+', cell, 65536]],
                                [ret, 0]
                            ],
                            [
                                '$x14',
                                [
                                    'and',
                                    ['!=', ['$x6', sp, 64], 0],
                                    ['>', ['load-acq', i64, ['i64->ptr', nsb], 32], ['+', [load, i64, ['i64->ptr', sp], 32], 1]]
                                ],
                                0
                            ]
                        ]
                    ],
                    [
                        '$x9',
                        [held, 0],
                        [
                            'if',
                            ['==', want, 0],
                            [progn, ['call-void', "rt_spin_lock", nsb], ['set!', held, 1]],
                            [
                                'let-mv',
                                [['_seen', i64], [ok, b1]],
                                [cas, i64, ['i64->ptr', nsb], 0, 0, 1],
                                ['$x15', ok, held, 1]
                            ]
                        ],
                        ['$x13', held, [ret, 0]],
                        [
                            '$x8',
                            [
                                ev,
                                ['ptr->i64', [alloca, 16]],
                                g1,
                                ['and', ['+', [shr, st, 8], 1], 16777215],
                                gen,
                                ['if', ['==', g1, 0], 1, g1],
                                epfd,
                                ['$x6', nsb, 8]
                            ],
                            ['call-void', "rt_acr_reactor_pack_ev", ev, 2147491847, ['$x28', gen, 32, ['+', fd, 1]]],
                            [
                                '$x9',
                                [rc, [call, "rt_acr_sys_epoll_ctl", epfd, 1, fd, ev]],
                                ['$x15', ['==', rc, -17], rc, [call, "rt_acr_sys_epoll_ctl", epfd, 3, fd, ev]],
                                ['$x11', ['<', rc, 0], ['call-void', "rt_spin_unlock", nsb], [ret, 0]]
                            ],
                            [call, "rt_acr_sys_epoll_ctl", [load, i64, ['i64->ptr', sp], 8], 2, fd, 0],
                            [store, i32, ['i64->ptr', stp], 0, [trunc, i32, ['or', [shl, gen, 8], ['and', st, 255]]]]
                        ],
                        ['store-rel', i64, ['i64->ptr', hp], 0, ['if', ['==', want, 0], 16777216, want]],
                        ['call-void', "rt_spin_unlock", nsb],
                        [ret, 1]
                    ]
                ]
            ]
        ]
    ].

%% Emit route locking for shard selection and re-homing.
% local
xa_acr_reactor_core_route_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_lock_route",
            [['$x7', fd, persist]],
            i64,
            [
                '$x8',
                [
                    fdst,
                    ['if', ['u<', fd, 1048576], ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0], 0],
                    hp,
                    ['$x12', fdst, ['$x40', fdst, 16, [shl, fd, 6]], 0],
                    cw,
                    ['if', ['!=', persist, 0], [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0], 0],
                    moves,
                    0
                ],
                [
                    'if',
                    ['and', ['!=', cw, 0], ['!=', hp, 0]],
                    [
                        '$x8',
                        [
                            cell0,
                            ['load-acq', i64, ['i64->ptr', hp], 0],
                            want0,
                            ['+', [load, i64, ['i64->ptr', cw], 72], 1],
                            shs0,
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]
                        ],
                        [
                            'if',
                            ['and', ['==', cell0, want0], ['!=', shs0, 0]],
                            [
                                '$x9',
                                [sp0, ['+', shs0, [shl, ['-', want0, 1], 7]]],
                                ['$x12', [xchg, i64, ['i64->ptr', sp0], 0, 1], ['call-void', "rt_spin_lock", sp0]],
                                ['$x14', ['==', ['load-acq', i64, ['i64->ptr', hp], 0], want0], sp0],
                                ['store-rel', i64, ['i64->ptr', sp0], 0, 0]
                            ]
                        ],
                        [
                            '$x13',
                            cell0,
                            [
                                '$x8',
                                [
                                    nws,
                                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0],
                                    want,
                                    [
                                        'if',
                                        ['and', ['>', nws, 1], ['!=', persist, 2]],
                                        ['+', [urem, [xadd, i64, ['i64->ptr', ['sym-addr', "acr_reactor_home_rr"]], 0, 1], nws], 1],
                                        want0
                                    ]
                                ],
                                [
                                    'if',
                                    ['and', ['!=', shs0, 0], ['<=', want, nws]],
                                    [
                                        '$x9',
                                        [sp, ['+', shs0, [shl, ['-', want, 1], 7]]],
                                        ['$x12', [xchg, i64, ['i64->ptr', sp], 0, 1], ['call-void', "rt_spin_lock", sp]],
                                        [
                                            'let-mv',
                                            [['_seen', i64], [ok, b1]],
                                            [cas, i64, ['i64->ptr', hp], 0, 0, want],
                                            ['if', ok, [ret, sp]]
                                        ],
                                        ['store-rel', i64, ['i64->ptr', sp], 0, 0]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x8',
                        [
                            tag,
                            ['$x13', hp, 0, ['and', ['load-acq', i64, ['i64->ptr', hp], 0], 65535]],
                            shs,
                            ['if', ['==', tag, 0], 0, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]],
                            sp,
                            [
                                'if',
                                ['==', tag, 0],
                                [call, "rt_acr_reactor_default_shard", fd],
                                ['+', shs, [shl, ['-', tag, 1], 7]]
                            ]
                        ],
                        ['$x12', [xchg, i64, ['i64->ptr', sp], 0, 1], ['call-void', "rt_spin_lock", sp]],
                        [
                            '$x11',
                            ['and', ['==', tag, 0], ['==', [call, "rt_acr_reactor_claim_fallback", hp], 0]],
                            ['call-void', "rt_spin_unlock", sp],
                            [continue]
                        ],
                        [
                            '$x9',
                            [cell, ['$x13', hp, 0, ['load-acq', i64, ['i64->ptr', hp], 0]]],
                            [
                                '$x11',
                                ['and', ['==', ['and', cell, 65535], tag], ['==', ['$x6', sp, 64], tag]],
                                ['if', ['or', ['==', hp, 0], ['>=', moves, 2], ['==', persist, 0]], [ret, sp]],
                                [
                                    '$x13',
                                    cw,
                                    [
                                        '$x9',
                                        [workers, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]],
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
                                                '$x9',
                                                [rh, [call, "rt_acr_reactor_rehome", sp, fd, hp, cell, 0, 0]],
                                                [
                                                    '$x12',
                                                    rh,
                                                    [
                                                        progn,
                                                        ['call-void', "rt_spin_unlock", sp],
                                                        ['if', ['==', rh, 3], ['call-void', "rt_acr_uring_retire", sp], ['$x23', moves, 1]],
                                                        [continue]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [ret, sp]
                                    ]
                                ],
                                [
                                    '$x9',
                                    [want, ['+', [load, i64, ['i64->ptr', cw], 72], 1]],
                                    [
                                        '$x11',
                                        ['==', want, tag],
                                        ['if', ['!=', cell, tag], ['store-rel', i64, ['i64->ptr', hp], 0, tag]],
                                        [ret, sp]
                                    ],
                                    [
                                        '$x9',
                                        [rh, [call, "rt_acr_reactor_rehome", sp, fd, hp, cell, want, ['if', ['==', persist, 2], 1, 0]]],
                                        ['if', ['==', rh, 0], [ret, sp]],
                                        [
                                            '$x11',
                                            ['==', rh, 3],
                                            ['call-void', "rt_spin_unlock", sp],
                                            ['call-void', "rt_acr_uring_retire", sp],
                                            [continue]
                                        ],
                                        ['set!', moves, ['if', ['==', rh, 2], 2, ['+', moves, 1]]]
                                    ]
                                ]
                            ]
                        ],
                        ['call-void', "rt_spin_unlock", sp]
                    ]
                ]
            ],
            [ret, 0]
        ]
    ].

%% Emit epoll event packing and the indexed deadline min-heap.
% local
xa_acr_reactor_core_heap_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_pack_ev",
            [['$x7', ev_ptr, ev_mask, data_val]],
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
            i64,
            ['if', ['or', ['<', fd, 0], ['>=', fd, 1048576]], [ret, 0]],
            [
                '$x9',
                [tbl, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [ret, ['$x40', tbl, 8, [shl, fd, 6]]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_heap_place",
            [['$x7', hp, i, dl, w]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [e, ['+', hp, [shl, i, 4]]],
                ['$x3', ['i64->ptr', e], 0, dl, 8, w],
                [store, i64, ['i64->ptr', w], 88, ['+', i, 1]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_heap_up",
            [['$x7', hp, i0, dl, w]],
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
                        '$x8',
                        [p, [shr, ['-', i, 1], 1], pe, ['+', hp, [shl, p, 4]], pdl, [load, i64, ['i64->ptr', pe], 0]],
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
            [['$x7', hp, n, i0, dl, w]],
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
                        '$x9',
                        [c, ['+', [shl, i, 1], 1]],
                        ['if', ['>=', c, n], [break]],
                        [
                            '$x9',
                            [cdl, ['$x6', ['+', hp, [shl, c, 4]], 0]],
                            [
                                'if',
                                ['<', ['+', c, 1], n],
                                [
                                    '$x9',
                                    [rdl, ['$x6', ['+', hp, [shl, ['+', c, 1], 4]], 0]],
                                    ['$x11', ['<', rdl, cdl], ['set!', c, ['+', c, 1]], ['set!', cdl, rdl]]
                                ]
                            ],
                            ['if', ['<=', dl, cdl], [break]],
                            ['call-void', "rt_acr_reactor_heap_place", hp, i, cdl, ['$x6', ['+', hp, [shl, c, 4]], 8]],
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
            [['$x7', sb, w]],
            i64,
            [
                '$x9',
                [
                    n,
                    ['$x6', sb, 104],
                    cap,
                    [load, i64, ['i64->ptr', sb], 112],
                    hp,
                    [load, i64, ['i64->ptr', sb], 96]
                ],
                [
                    'if',
                    ['>=', n, cap],
                    [
                        '$x9',
                        [ncap, ['if', ['==', cap, 0], 256, [shl, cap, 1]]],
                        ['if', ['>', ncap, 268435456], [ret, -12]],
                        [
                            '$x9',
                            [nb, [sys, mmap, 0, [shl, ncap, 4], 3, 34, -1, 0]],
                            ['if', ['or', ['<=', nb, 0], ['u>', nb, -4096]], [ret, -12]],
                            ['if', ['>', n, 0], [memcpy, ['i64->ptr', nb], ['i64->ptr', hp], [shl, n, 4]]],
                            ['if', ['!=', hp, 0], ['sys-void', munmap, hp, [shl, cap, 4]]],
                            ['$x3', ['i64->ptr', sb], 96, nb, 112, ncap],
                            ['set!', hp, nb]
                        ]
                    ]
                ],
                ['store-rel', i64, ['i64->ptr', sb], 104, ['+', n, 1]],
                ['call-void', "rt_acr_reactor_heap_up", hp, n, [load, i64, ['i64->ptr', w], 32], w],
                [ret, 0]
            ]
        ]
    ].

%% Emit heap removal, waiter link/unlink and one-shot rearm or delete.
% local
xa_acr_reactor_core_link_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_heap_remove",
            [['$x7', sb, w]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [hi, ['$x6', w, 88], cnt, ['$x6', sb, 104], hp, [load, i64, ['i64->ptr', sb], 96]],
                [store, i64, ['i64->ptr', w], 88, 0],
                ['if', ['or', ['<=', hi, 0], ['>', hi, cnt]], [ret]],
                ['if', ['!=', ['$x6', ['+', hp, [shl, ['-', hi, 1], 4]], 8], w], [ret]],
                [
                    '$x9',
                    [i, ['-', hi, 1], n, ['-', cnt, 1]],
                    [store, i64, ['i64->ptr', sb], 104, n],
                    [
                        '$x13',
                        n,
                        [
                            '$x9',
                            [hint, ['if', ['==', [load, i64, ['i64->ptr', sb], 64], 0], 32, 40]],
                            ['store-rel', i64, ['i64->ptr', ['+', sb, hint]], 0, 0]
                        ]
                    ],
                    ['if', ['==', i, n], [ret]],
                    [
                        '$x8',
                        [le, ['+', hp, [shl, n, 4]], ldl, ['$x6', le, 0], lw, ['$x6', le, 8]],
                        [
                            'if',
                            ['and', ['>', i, 0], ['<', ldl, ['$x6', ['+', hp, [shl, [shr, ['-', i, 1], 1], 4]], 0]]],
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
            [['$x7', whd, w]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [old_hd, ['$x6', whd, 0]],
                ['$x3', ['i64->ptr', w], 0, old_hd, 8, 0],
                ['if', ['!=', old_hd, 0], [store, i64, ['i64->ptr', old_hd], 8, w]],
                [store, i64, ['i64->ptr', whd], 0, w],
                ['$x3', ['i64->ptr', w], 120, 0, 128, 0],
                [
                    '$x8',
                    [
                        wfd,
                        [load, i64, ['i64->ptr', w], 16],
                        fdst,
                        [
                            'if',
                            ['u<', wfd, 1048576],
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0],
                            0
                        ],
                        wp,
                        ['$x12', fdst, ['$x40', fdst, 8, [shl, wfd, 6]], 0]
                    ],
                    [
                        '$x12',
                        wp,
                        [
                            '$x9',
                            [fh, [load, i64, ['i64->ptr', wp], 0]],
                            [store, i64, ['i64->ptr', w], 120, fh],
                            ['if', ['!=', fh, 0], [store, i64, ['i64->ptr', fh], 128, w]],
                            [store, i64, ['i64->ptr', wp], 0, w]
                        ]
                    ]
                ]
            ],
            [
                '$x8',
                [sb, ['-', whd, 24], owner, [load, i64, ['i64->ptr', sb], 64]],
                [
                    '$x12',
                    owner,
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
            [['$x7', whd, w]],
            '->',
            nil,
            [attrs, noguard],
            ['$x12', ['$x6', w, 88], ['call-void', "rt_acr_reactor_heap_remove", ['-', whd, 24], w]],
            [
                '$x8',
                [
                    nxt,
                    ['$x6', w, 0],
                    prv,
                    [load, i64, ['i64->ptr', w], 8],
                    wfd,
                    [load, i64, ['i64->ptr', w], 16],
                    fdst,
                    [
                        'if',
                        ['u<', wfd, 1048576],
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0],
                        0
                    ],
                    wp,
                    ['$x12', fdst, ['$x40', fdst, 8, [shl, wfd, 6]], 0]
                ],
                ['$x12', prv, [store, i64, ['i64->ptr', prv], 0, nxt], [store, i64, ['i64->ptr', whd], 0, nxt]],
                ['$x12', nxt, [store, i64, ['i64->ptr', nxt], 8, prv]],
                [
                    '$x12',
                    wp,
                    [
                        '$x9',
                        [fn, [load, i64, ['i64->ptr', w], 120], fp, ['$x6', w, 128]],
                        [
                            'if',
                            ['!=', fp, 0],
                            [store, i64, ['i64->ptr', fp], 120, fn],
                            ['if', ['==', [load, i64, ['i64->ptr', wp], 0], w], [store, i64, ['i64->ptr', wp], 0, fn]]
                        ],
                        ['if', ['!=', fn, 0], [store, i64, ['i64->ptr', fn], 128, fp]]
                    ]
                ],
                ['$x3', ['i64->ptr', w], 0, 0, 8, 0, 120, 0, 128, 0],
                [
                    '$x9',
                    [sb, ['-', whd, 24]],
                    [
                        '$x12',
                        [load, i64, ['i64->ptr', sb], 64],
                        [
                            '$x9',
                            [ring, [load, i64, ['i64->ptr', sb], 48], remaining, ['-', [load, i64, ['i64->ptr', sb], 32], 1]],
                            [
                                '$x12',
                                ring,
                                [
                                    progn,
                                    ['if', ['==', ['$x6', ring, 280], w], [store, i64, ['i64->ptr', ring], 280, nxt]],
                                    ['if', ['==', ['$x6', w, 112], 6], ['store-rel', i64, ['i64->ptr', ring], 4200, 1]]
                                ]
                            ],
                            [
                                '$x13',
                                remaining,
                                [progn, ['store-rel', i64, ['i64->ptr', sb], 80, 0], ['store-rel', i64, ['i64->ptr', sb], 40, 0]]
                            ],
                            ['store-rel', i64, ['i64->ptr', sb], 32, remaining]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_fd_iter",
            [['$x7', whd, fd]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                '$x9',
                [wp, [call, "rt_acr_reactor_fdwt_ptr", fd]],
                ['$x13', wp, [ret, ['$x6', whd, 0], 0]],
                [ret, [load, i64, ['i64->ptr', wp], 0], 120]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_rearm_or_del_locked",
            [['$x7', whd, epfd, fd]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['<', fd, 0], [ret]],
            [
                'let-mv',
                [[c0, i64], [noff, i64]],
                [call, "rt_acr_reactor_fd_iter", whd, fd],
                [
                    '$x9',
                    [cur, c0, mask, 0, rep, 0],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            '$x11',
                            ['and', ['==', [load, i64, ['i64->ptr', cur], 16], fd], ['==', ['$x6', cur, 112], 0]],
                            ['set!', mask, ['or', mask, [load, i64, ['i64->ptr', cur], 24]]],
                            ['$x13', rep, ['set!', rep, cur]]
                        ],
                        ['set!', cur, ['$x6', ['+', cur, noff], 0]]
                    ],
                    [
                        '$x13',
                        rep,
                        [call, "rt_acr_sys_epoll_ctl", epfd, 2, fd, 0],
                        [
                            '$x9',
                            [ev_i, ['ptr->i64', [alloca, 16]]],
                            [
                                'call-void',
                                "rt_acr_reactor_pack_ev",
                                ev_i,
                                ['or', mask, 1073741824],
                                ['$x28', ['$x6', rep, 136], 32, ['+', fd, 1]]
                            ],
                            [
                                '$x9',
                                [rc, [call, "rt_acr_sys_epoll_ctl", epfd, 3, fd, ev_i]],
                                ['if', ['==', rc, -2], [call, "rt_acr_sys_epoll_ctl", epfd, 1, fd, ev_i]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Emit fd state/epoch pointers, edge-trigger checks, wake lists and the timed epoll wait.
% local
xa_acr_reactor_core_fdst_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_fdst_ptr",
            [[fd, i64]],
            i64,
            ['if', ['or', ['<', fd, 0], ['>=', fd, 1048576]], [ret, 0]],
            [
                '$x9',
                [tbl, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [ret, ['+', tbl, [shl, fd, 6]]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_fdep_ptr",
            [[fd, i64]],
            i64,
            ['if', ['or', ['<', fd, 0], ['>=', fd, 1048576]], [ret, 0]],
            [
                '$x9',
                [tbl, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]],
                ['if', ['==', tbl, 0], [ret, 0]],
                [ret, ['$x40', tbl, 4, [shl, fd, 6]]]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_fd_et_locked",
            [[fd, i64]],
            i64,
            [
                '$x9',
                [sp, [call, "rt_acr_reactor_fdst_ptr", fd]],
                ['if', ['==', sp, 0], [ret, 0]],
                [ret, ['$x12', ['and', [zext, i64, [load, i32, ['i64->ptr', sp], 0]], 128], 1, 0]]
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
                '$x9',
                [cur, wake_head],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        '$x9',
                        [nxt, [load, i64, ['i64->ptr', cur], 0], act, [load, i64, ['i64->ptr', cur], 40]],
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
            [['$x7', dl, now]],
            i64,
            ['if', ['==', dl, 0], [ret, -1]],
            ['if', ['or', ['<', now, 0], ['<=', dl, now]], [ret, 0]],
            ['$x9', [d, ['-', dl, now]], [ret, ['if', ['>=', d, 1000000000], 1000000000, d]]]
        ],
        [
            routine,
            "rt_acr_reactor_epoll_wait",
            [['$x7', epfd, buf, ns, ts]],
            i64,
            [
                impl,
                [
                    android,
                    ['$x16', ['<=', ns, 0], "rt_acr_sys_epoll_pwait", epfd, buf, 64, ns, 0, 8],
                    [tailcall, "rt_acr_sys_epoll_pwait", epfd, buf, 64, [sdiv, ['+', ns, 999999], 1000000], 0, 8]
                ],
                [
                    portable,
                    ['$x16', ['<=', ns, 0], "rt_acr_sys_epoll_pwait", epfd, buf, 64, ns, 0, 8],
                    [
                        '$x16',
                        ['>=', ns, 10000000],
                        "rt_acr_sys_epoll_pwait",
                        epfd,
                        buf,
                        64,
                        [sdiv, ['+', ns, 999999], 1000000],
                        0,
                        8
                    ],
                    [
                        '$x9',
                        [disabled, ['sym-addr', "acr_reactor_no_pwait2"]],
                        [
                            '$x13',
                            ['load-acq', i64, ['i64->ptr', disabled], 0],
                            [
                                '$x9',
                                [sec, ['if', ['>=', ns, 1000000000], 1, 0]],
                                ['$x3', ['i64->ptr', ts], 0, sec, 8, ['-', ns, ['*', sec, 1000000000]]],
                                [
                                    '$x9',
                                    [rc, [call, "rt_acr_sys_epoll_pwait2", epfd, buf, 64, ts, 0, 8]],
                                    ['if', ['and', ['!=', rc, -38], ['!=', rc, -1], ['!=', rc, -13]], [ret, rc]],
                                    ['store-rel', i64, ['i64->ptr', disabled], 0, 1]
                                ]
                            ]
                        ]
                    ],
                    [tailcall, "rt_acr_sys_epoll_pwait", epfd, buf, 64, [sdiv, ['+', ns, 999999], 1000000], 0, 8]
                ]
            ]
        ]
    ].

%% Emit bounded hit-adaptive active-worker epoll micro-recheck before OS sleep.
% local
xa_acr_reactor_core_repoll_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_epoll_repoll",
            [['$x7', w, epfd, ev_buf, self_act]],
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
                        ['set!', bud, 1]
                    ]
                ],
                [
                    'let',
                    [[r, i64, 0]],
                    [
                        while,
                        ['<', r, bud],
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
                                        ['!=', ['load-acq', i64, ['i64->ptr', self_act], 216], 0],
                                        ['==', ['load-acq', i64, ['i64->ptr', self_act], 192], 2]
                                    ],
                                    [ret, 0]
                                ],
                                ['spin-hint'],
                                ['spin-hint'],
                                ['spin-hint'],
                                ['spin-hint'],
                                ['$x23', s, 4]
                            ]
                        ],
                        [
                            '$x9',
                            [n, [call, "rt_acr_sys_epoll_pwait", epfd, ev_buf, 64, 0, 0, 8]],
                            [
                                '$x11',
                                ['>', n, 0],
                                [store, i64, ['i64->ptr', ['+', stc, 128088]], 0, ['if', ['<', bud, 3], ['+', bud, 1], 3]],
                                [ret, n]
                            ],
                            ['if', ['<', n, 0], [ret, n]]
                        ],
                        ['set!', r, ['+', r, 1]]
                    ]
                ],
                [store, i64, ['i64->ptr', ['+', stc, 128088]], 0, 0],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_arm_rel_idle",
            [['$x7', w, sh, stc, is_own, take_first]],
            i64,
            [
                'let',
                [[now2, i64, [call, "rt_acr_now_ns"]]],
                [
                    'if',
                    [
                        'and',
                        ['!=', is_own, 0],
                        ['>', now2, 0],
                        ['>', now2, [load, i64, ['i64->ptr', ['+', stc, 126464]], 0]]
                    ],
                    [store, i64, ['i64->ptr', ['+', stc, 126464]], 0, now2]
                ],
                ['call-void', "rt_spin_lock", sh],
                [
                    'let-mv',
                    [['_nx', i64], [wake, i64]],
                    [call, "rt_acr_reactor_expire_locked", sh, ['if', ['<', now2, 0], 9223372036854775807, now2], 0],
                    ['call-void', "rt_spin_unlock", sh],
                    ['$x12', is_own, [store, i64, ['i64->ptr', ['+', stc, 127512]], 0, 0]],
                    ['$x12', wake, [ret, [call, "rt_acr_wake_batch_on_worker", w, wake, take_first]]],
                    [ret, 0]
                ]
            ]
        ]
    ].

%% Emit shard polling and the stalled-peer probe.
% local
xa_acr_reactor_core_poll_routines() ->
    [[routine, "rt_acr_reactor_poll_shard_ex", [['$x7', w, sid, blocking, timer_dl, take_first, out_act]], '->', nil, [attrs, noguard], ['let', [[shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]]], ['if', ['==', shs, 0], [ret]], ['let', [[nsh, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]]], ['if', ['or', ['<', sid, 0], ['>=', sid, nsh]], [ret]], ['$x9', [sh, ['+', shs, [shl, sid, 7]]], [
        'if',
        [
            'and',
            ['<=', ['load-acq', i64, ['i64->ptr', sh], 32], 0],
            ['==', ['load-acq', i64, ['i64->ptr', sh], 48], 0]
        ],
        [ret]
    ], [
        '$x9',
        [held, 0],
        [
            while,
            ['==', held, 0],
            [
                'let-mv',
                [['_old', i64], [ok, b1]],
                [cas, i64, ['i64->ptr', sh], 88, 0, 1],
                ['if', ok, ['set!', held, 1], ['$x13', blocking, [ret], ['spin-hint']]]
            ]
        ]
    ], [
        '$x8',
        [
            first_act,
            0,
            ndl,
            ['load-acq', i64, ['i64->ptr', sh], 40],
            is_own,
            ['if', ['==', sid, [load, i64, ['i64->ptr', w], 72]], 1, 0],
            stc,
            [load, i64, ['i64->ptr', w], 48],
            def_rel,
            ['$x12', ['and', ['load-acq', i64, ['i64->ptr', sh], 80], 2], 1, 0],
            need_clk,
            [
                'if',
                [
                    'or',
                    ['!=', ndl, 0],
                    ['and', ['!=', blocking, 0], ['or', ['>', timer_dl, 0], ['!=', def_rel, 0]]],
                    ['and', ['!=', def_rel, 0], ['==', is_own, 0]]
                ],
                1,
                0
            ],
            now,
            0,
            arm_now,
            0,
            ns,
            0,
            do_wait,
            1
        ],
        [
            'if',
            ['and', ['==', need_clk, 0], ['!=', def_rel, 0], ['!=', is_own, 0]],
            [
                '$x9',
                [pc_d, ['+', ['$x6', ['+', stc, 128104], 0], 1]],
                [store, i64, ['i64->ptr', ['+', stc, 128104]], 0, pc_d],
                [
                    '$x15',
                    ['or', ['==', ['and', pc_d, 3], 0], ['<=', [load, i64, ['i64->ptr', ['+', stc, 127512]], 0], 1]],
                    need_clk,
                    1
                ]
            ]
        ],
        ['$x12', need_clk, ['set!', now, [call, "rt_acr_now_ns"]]],
        [
            '$x12',
            is_own,
            [
                progn,
                [
                    'if',
                    ['and', ['>', now, 0], ['>', now, [load, i64, ['i64->ptr', ['+', stc, 126464]], 0]]],
                    [store, i64, ['i64->ptr', ['+', stc, 126464]], 0, now]
                ],
                [
                    '$x13',
                    def_rel,
                    [store, i64, ['i64->ptr', ['+', stc, 127512]], 0, 0],
                    [
                        '$x12',
                        need_clk,
                        [
                            '$x9',
                            [t0, [load, i64, ['i64->ptr', ['+', stc, 127512]], 0]],
                            [
                                'if',
                                ['<=', t0, 1],
                                ['if', ['>', now, 0], [store, i64, ['i64->ptr', ['+', stc, 127512]], 0, now]],
                                ['$x15', ['or', ['<', now, t0], ['>=', ['-', now, t0], 12000000]], arm_now, 1]
                            ]
                        ]
                    ]
                ]
            ],
            ['$x15', ['and', ['!=', def_rel, 0], ['==', blocking, 0]], arm_now, 1]
        ],
        [
            while,
            ['or', ['!=', arm_now, 0], ['and', ['!=', ndl, 0], ['or', ['<', now, 0], ['>=', now, ndl]]]],
            ['set!', arm_now, 0],
            ['call-void', "rt_spin_lock", sh],
            [
                'let-mv',
                [[next, i64], [wake, i64]],
                [call, "rt_acr_reactor_expire_locked", sh, ['if', ['<', now, 0], 9223372036854775807, now], 0],
                ['call-void', "rt_spin_unlock", sh],
                ['$x10', ndl, next, def_rel, 0],
                ['$x12', is_own, [store, i64, ['i64->ptr', ['+', stc, 127512]], 0, 0]],
                [
                    '$x12',
                    wake,
                    [
                        '$x9',
                        [first, [call, "rt_acr_wake_batch_on_worker", w, wake, ['if', ['==', first_act, 0], take_first, 0]]],
                        ['$x15', ['!=', first, 0], first_act, first]
                    ]
                ]
            ]
        ],
        [
            'if',
            ['and', ['==', first_act, 0], ['!=', do_wait, 0], ['!=', blocking, 0]],
            [
                '$x8',
                [
                    cap_rel,
                    ['if', ['and', ['!=', def_rel, 0], ['>', now, 0]], ['+', now, 2000000], 0],
                    eff_ndl,
                    ['if', ['and', ['!=', cap_rel, 0], ['or', ['==', ndl, 0], ['<', cap_rel, ndl]]], cap_rel, ndl],
                    early,
                    [
                        'if',
                        ['and', ['>', timer_dl, 0], ['or', ['==', eff_ndl, 0], ['<', timer_dl, eff_ndl]]],
                        timer_dl,
                        eff_ndl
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
                    '$x9',
                    [ndl2, ['load-acq', i64, ['i64->ptr', sh], 40]],
                    [
                        '$x11',
                        ['and', ['!=', ndl2, 0], ['or', ['==', early, 0], ['<', ndl2, early]]],
                        ['if', ['==', now, 0], ['set!', now, [call, "rt_acr_now_ns"]]],
                        ['set!', ns, [call, "rt_acr_reactor_timeout_ns", ndl2, now]],
                        [xchg, i64, ['i64->ptr', sh], 72, ['+', now, ['*', [sdiv, ['+', ns, 999999], 1000000], 1000000]]]
                    ]
                ],
                ['$x15', ['!=', ['load-acq', i64, ['i64->ptr', w], 176], 2], do_wait, 0]
            ]
        ],
        [
            '$x9',
            [ring, [load, i64, ['i64->ptr', sh], 48]],
            [
                'if',
                ['and', ['!=', ring, 0], ['==', first_act, 0], ['!=', do_wait, 0]],
                [
                    '$x8',
                    [
                        own,
                        ['if', ['==', sid, [load, i64, ['i64->ptr', w], 72]], 1, 0],
                        wake,
                        [call, "rt_acr_uring_inline_poll", sh, ring, ns, own]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['==', wake, 0],
                            ['==', blocking, 0],
                            ['!=', take_first, 0],
                            ['!=', own, 0],
                            ['==', ['load-acq', i64, ['i64->ptr', sh], 48], ring],
                            ['or', ['==', ndl, 0], ['>', ['-', ndl, now], 1000000]],
                            ['!=', ['load-acq', i64, ['i64->ptr', ring], 232], 0],
                            ['==', ['load-acq', i64, ['i64->ptr', ring], 216], 0],
                            ['==', ['$x6', ring, 176], 1],
                            ['==', ['load-acq', i64, ['i64->ptr', ring], 392], 0]
                        ],
                        [
                            '$x9',
                            [sa, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122888]], 0]],
                            [
                                '$x15',
                                ['and', ['!=', sa, 0], ['!=', [call, "rt_acr_uring_repoll", w, ring, sa], 0]],
                                wake,
                                [call, "rt_acr_uring_inline_poll", sh, ring, 0, own]
                            ]
                        ]
                    ],
                    [
                        '$x12',
                        wake,
                        [
                            progn,
                            [
                                'if',
                                ['and', ['!=', blocking, 0], ['!=', own, 0], ['==', ['$x6', ['+', stc, 128088], 0], 0]],
                                [store, i64, ['i64->ptr', ['+', stc, 128088]], 0, 2]
                            ],
                            ['set!', first_act, [call, "rt_acr_wake_batch_on_worker", w, wake, take_first]]
                        ],
                        [
                            '$x15',
                            ['and', ['!=', blocking, 0], ['!=', def_rel, 0]],
                            first_act,
                            [call, "rt_acr_reactor_arm_rel_idle", w, sh, stc, is_own, take_first]
                        ]
                    ],
                    ['set!', do_wait, 0]
                ]
            ]
        ],
        [
            'if',
            ['and', ['==', first_act, 0], ['!=', do_wait, 0]],
            [
                '$x8',
                [
                    epfd_w,
                    ['$x6', sh, 8],
                    ev_buf,
                    ['ptr->i64', [alloca, 1024]],
                    ts,
                    ['ptr->i64', [alloca, 16]],
                    n,
                    [
                        '$x13',
                        blocking,
                        [call, "rt_acr_sys_epoll_pwait", epfd_w, ev_buf, 64, 0, 0, 8],
                        [call, "rt_acr_reactor_epoll_wait", epfd_w, ev_buf, ns, ts]
                    ]
                ],
                [
                    'if',
                    [
                        'and',
                        ['==', n, 0],
                        ['==', blocking, 0],
                        ['!=', take_first, 0],
                        ['!=', is_own, 0],
                        ['or', ['==', ndl, 0], ['>', ['-', ndl, now], 1000000]]
                    ],
                    [
                        '$x9',
                        [sa, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122888]], 0]],
                        ['$x15', ['!=', sa, 0], n, [call, "rt_acr_reactor_epoll_repoll", w, epfd_w, ev_buf, sa]]
                    ]
                ],
                [
                    'if',
                    ['>', n, 0],
                    [
                        progn,
                        [
                            'if',
                            ['and', ['!=', blocking, 0], ['!=', is_own, 0], ['>=', n, 2]],
                            [store, i64, ['i64->ptr', ['+', stc, 128088]], 0, 1]
                        ],
                        ['if', ['!=', [xchg, i64, ['i64->ptr', sh], 0, 1], 0], ['call-void', "rt_spin_lock", sh]],
                        [
                            'let-mv',
                            [[wake, i64], [info, i64]],
                            [call, "rt_acr_reactor_dispatch_locked", sh, ev_buf, n, 0],
                            ['store-rel', i64, ['i64->ptr', sh], 0, 0],
                            [
                                'if',
                                ['and', ['!=', ['and', info, 1], 0], ['==', sid, [load, i64, ['i64->ptr', w], 72]]],
                                ['call-void', "rt_acr_reactor_evfd_drain", sh]
                            ],
                            ['$x12', wake, ['set!', first_act, [call, "rt_acr_wake_batch_on_worker", w, wake, take_first]]]
                        ]
                    ],
                    [
                        '$x15',
                        ['and', ['==', n, 0], ['!=', blocking, 0], ['!=', def_rel, 0]],
                        first_act,
                        [call, "rt_acr_reactor_arm_rel_idle", w, sh, stc, is_own, take_first]
                    ]
                ]
            ]
        ],
        ['$x12', blocking, ['store-rel', i64, ['i64->ptr', sh], 72, 0]],
        ['store-rel', i64, ['i64->ptr', sh], 88, 0],
        ['$x12', ['load-acq', i64, ['i64->ptr', sh], 56], ['call-void', "rt_acr_upb_accept_release", sh]],
        ['$x12', out_act, [store, i64, ['i64->ptr', out_act], 0, first_act]]
    ]]]]], [
        routine,
        "rt_acr_reactor_poll_shard",
        [['$x7', w, blocking, timer_dl, take_first, out_act]],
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
    ]].

%% Emit the stalled-peer progress detector used by steal-polling.
% local
xa_acr_reactor_core_stalled_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_peer_stalled",
            [['$x7', w, sid, own]],
            i64,
            [
                '$x8',
                [
                    snap,
                    ['$x40', [load, i64, ['i64->ptr', w], 48], 118784, [shl, ['and', sid, 255], 4]],
                    tk,
                    [
                        '+',
                        [shl, ['load-acq', i64, ['i64->ptr', own], 144], 7],
                        ['load-acq', i64, ['i64->ptr', own], 120]
                    ]
                ],
                [
                    '$x11',
                    ['!=', tk, [load, i64, ['i64->ptr', snap], 0]],
                    ['$x3', ['i64->ptr', snap], 0, tk, 8, 0],
                    [ret, 0]
                ],
                [
                    '$x9',
                    [now, [call, "rt_acr_now_ns"], t0, [load, i64, ['i64->ptr', snap], 8]],
                    [
                        '$x11',
                        ['==', t0, 0],
                        [store, i64, ['i64->ptr', snap], 8, ['if', ['<=', now, 0], 1, now]],
                        [ret, 0]
                    ],
                    [ret, ['if', ['or', ['<', now, t0], ['>=', ['-', now, t0], 200000]], 1, 0]]
                ]
            ]
        ]
    ].

%% Emit peer-shard poll stealing and final-close fd deregistration.
% local
xa_acr_reactor_core_steal_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_steal_poll_peers",
            [['$x7', w, take_first, out_act, out_dl]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [
                    shs,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0],
                    nsh,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0],
                    warr,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0],
                    nw,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_nworkers"]], 0]
                ],
                ['if', ['or', ['==', shs, 0], ['<=', nsh, 1], ['==', warr, 0], ['<=', nw, 1]], [ret]],
                [
                    '$x9',
                    [wid, [load, i64, ['i64->ptr', w], 72], lim, ['if', ['<', nsh, nw], nsh, nw], now_p, 0, sid, 0],
                    [
                        while,
                        ['<', sid, lim],
                        [
                            'if',
                            ['!=', sid, wid],
                            [
                                '$x9',
                                [sh, ['+', shs, [shl, sid, 7]], own, ['+', warr, ['*', sid, 192]]],
                                [
                                    '$x9',
                                    [
                                        omode,
                                        ['load-acq', i64, ['i64->ptr', own], 176],
                                        fw,
                                        ['and', ['load-acq', i64, ['i64->ptr', sh], 80], 1],
                                        stalled,
                                        0
                                    ],
                                    [
                                        '$x11',
                                        ['or', ['==', omode, 0], ['!=', fw, 0]],
                                        [
                                            '$x11',
                                            ['and', ['!=', omode, 2], ['!=', [call, "rt_acr_reactor_peer_stalled", w, sid, own], 0]],
                                            ['set!', stalled, 1],
                                            [
                                                '$x11',
                                                ['>', ['load-acq', i64, ['i64->ptr', sh], 32], 0],
                                                ['call-void', "rt_acr_reactor_poll_shard_ex", w, sid, 0, 0, take_first, out_act],
                                                ['if', ['and', ['!=', out_act, 0], ['!=', ['$x6', out_act, 0], 0]], [ret]]
                                            ]
                                        ],
                                        [
                                            '$x12',
                                            out_dl,
                                            [
                                                'if',
                                                ['or', ['!=', stalled, 0], ['!=', fw, 0]],
                                                [
                                                    '$x11',
                                                    ['>', ['load-acq', i64, ['i64->ptr', sh], 32], 0],
                                                    ['$x13', now_p, ['set!', now_p, [call, "rt_acr_now_ns"]]],
                                                    [
                                                        'if',
                                                        ['>', now_p, 0],
                                                        [
                                                            '$x8',
                                                            [
                                                                sdl,
                                                                ['load-acq', i64, ['i64->ptr', sh], 40],
                                                                cap_dl,
                                                                ['+', now_p, 2000000],
                                                                want,
                                                                ['if', ['and', ['>', sdl, now_p], ['<', sdl, cap_dl]], sdl, cap_dl],
                                                                cur_d,
                                                                ['$x6', out_dl, 0]
                                                            ],
                                                            ['if', ['or', ['==', cur_d, 0], ['<', want, cur_d]], [store, i64, ['i64->ptr', out_dl], 0, want]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    progn,
                                                    ['$x13', now_p, ['set!', now_p, [call, "rt_acr_now_ns"]]],
                                                    [
                                                        'if',
                                                        ['>', now_p, 0],
                                                        [
                                                            '$x9',
                                                            [want, ['+', now_p, 2000000], cur_d, ['$x6', out_dl, 0]],
                                                            ['if', ['or', ['==', cur_d, 0], ['<', want, cur_d]], [store, i64, ['i64->ptr', out_dl], 0, want]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['$x23', sid, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_lock_delete",
            [[fd, i64]],
            i64,
            [
                while,
                ['==', 1, 1],
                [
                    '$x9',
                    [sb, [call, "rt_acr_reactor_lock_home", fd]],
                    ['$x13', [call, "rt_acr_uring_handoff_locked", sb], [ret, sb]],
                    ['call-void', "rt_acr_uring_kick", sb],
                    ['call-void', "rt_spin_unlock", sb],
                    [while, ['!=', ['load-acq', i64, ['i64->ptr', sb], 88], 0], ['spin-hint']]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_acr_reactor_del_fd",
            [['$x7', fd, sync]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret]],
            [
                '$x8',
                [sp, [call, "rt_acr_reactor_lock_delete", fd], epfd, ['load-acq', i64, ['i64->ptr', sp], 8]],
                [
                    '$x9',
                    [
                        whd,
                        ['+', sp, 24],
                        wake_head,
                        0,
                        moved,
                        0,
                        ring,
                        ['$x13', ['$x6', sp, 64], 0, ['$x6', sp, 48]],
                        retire,
                        [
                            'if',
                            ['and', ['!=', ['$x6', sp, 64], 0], ['!=', ['$x6', sp, 48], 0]],
                            [call, "rt_acr_uring_forget_locked", sp, fd],
                            0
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
                        ['$x13', [call, "rt_acr_uring_submit_locked", sp, ring], ['set!', retire, 1]]
                    ],
                    [call, "rt_acr_sys_epoll_ctl", epfd, 2, fd, 0],
                    [
                        '$x8',
                        [stp, [call, "rt_acr_reactor_fdst_ptr", fd], st, ['$x13', stp, 0, ['$x29', ['i64->ptr', stp], 0]]],
                        ['set!', moved, ['and', st, 32]],
                        ['$x12', stp, [store, i32, ['i64->ptr', stp], 0, [trunc, i32, ['and', st, -256]]]]
                    ],
                    [
                        'let-mv',
                        [[c0, i64], [noff, i64]],
                        [call, "rt_acr_reactor_fd_iter", whd, fd],
                        [
                            '$x9',
                            [cur, c0],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    '$x9',
                                    [nxt, ['$x6', ['+', cur, noff], 0]],
                                    [
                                        '$x11',
                                        ['==', [load, i64, ['i64->ptr', cur], 16], fd],
                                        ['call-void', "rt_acr_reactor_unlink_locked", whd, cur],
                                        [
                                            '$x12',
                                            ['and', ['$x6', cur, 112], 1],
                                            ['call-void', "rt_acr_uring_cancel_locked", sp, cur, -9],
                                            [progn, ['$x3', ['i64->ptr', cur], 48, -9, 0, wake_head], ['set!', wake_head, cur]]
                                        ]
                                    ],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ]
                    ],
                    [
                        '$x9',
                        [hp, [call, "rt_acr_reactor_fdsh_ptr", fd]],
                        ['if', ['!=', hp, 0], ['store-rel', i64, ['i64->ptr', hp], 0, 0]]
                    ],
                    ['call-void', "rt_spin_unlock", sp],
                    ['$x12', retire, ['call-void', "rt_acr_uring_retire", sp]],
                    ['$x12', wake_head, ['call-void', "rt_acr_reactor_wake_list", wake_head]],
                    [
                        'if',
                        ['and', ['!=', sync, 0], ['or', ['!=', ring, 0], ['!=', moved, 0]]],
                        ['call-void', "rt_acr_uring_close_sync", sp, moved, 1]
                    ]
                ]
            ]
        ]
    ].

%% Emit waiter cancellation by predicate, close key and close key plus fd.
% local
xa_acr_reactor_core_cancel_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_cancel_where",
            [['$x7', off, key, res]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret]],
            [
                '$x9',
                [
                    ns,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nshards"]], 0],
                    base,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_shard_base"]], 0],
                    si,
                    0
                ],
                [
                    'if',
                    ['and', ['>', ns, 0], ['!=', base, 0]],
                    [
                        while,
                        ['<', si, ns],
                        [
                            '$x8',
                            [
                                sb,
                                ['+', base, [shl, si, 7]],
                                rlk,
                                sb,
                                epfd,
                                ['load-acq', i64, ['i64->ptr', sb], 8],
                                whd,
                                ['+', sb, 24],
                                wake_head,
                                0
                            ],
                            ['call-void', "rt_spin_lock", rlk],
                            [
                                '$x9',
                                [cur, ['$x6', whd, 0]],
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
                                                ['==', ['$x6', ['+', cur, off], 0], key],
                                                ['and', ['==', off, 64], ['==', ['$x6', cur, 80], key]]
                                            ],
                                            [
                                                '$x9',
                                                [wfd, [load, i64, ['i64->ptr', cur], 16]],
                                                ['call-void', "rt_acr_reactor_unlink_locked", whd, cur],
                                                [
                                                    '$x12',
                                                    ['$x6', cur, 112],
                                                    ['call-void', "rt_acr_uring_cancel_locked", sb, cur, res],
                                                    [
                                                        progn,
                                                        [
                                                            '$x13',
                                                            [call, "rt_acr_reactor_fd_et_locked", wfd],
                                                            ['call-void', "rt_acr_reactor_rearm_or_del_locked", whd, epfd, wfd]
                                                        ],
                                                        ['$x3', ['i64->ptr', cur], 48, res, 0, wake_head],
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
                            ['$x12', wake_head, ['call-void', "rt_acr_reactor_wake_list", wake_head]]
                        ],
                        ['set!', si, ['+', si, 1]]
                    ]
                ]
            ],
            [
                '$x9',
                [
                    wshs,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0],
                    nwsh,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]
                ],
                [
                    'if',
                    ['and', ['!=', wshs, 0], ['>', nwsh, 0]],
                    [
                        '$x9',
                        [ws, 0],
                        [
                            while,
                            ['<', ws, nwsh],
                            [
                                '$x9',
                                [sh, ['+', wshs, [shl, ws, 7]], wh2, 0, retire, 0],
                                ['call-void', "rt_spin_lock", sh],
                                [
                                    '$x8',
                                    [swhd, ['+', sh, 24], cur, ['$x6', swhd, 0]],
                                    [
                                        while,
                                        ['!=', cur, 0],
                                        [
                                            'let',
                                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                            [
                                                '$x11',
                                                [
                                                    'or',
                                                    ['==', ['$x6', ['+', cur, off], 0], key],
                                                    ['and', ['==', off, 64], ['==', ['$x6', cur, 80], key]]
                                                ],
                                                ['call-void', "rt_acr_reactor_unlink_locked", swhd, cur],
                                                [
                                                    'if',
                                                    ['==', ['$x6', cur, 112], 2],
                                                    [
                                                        '$x8',
                                                        [fd, [load, i64, ['i64->ptr', cur], 16], sp, [call, "rt_acr_reactor_fdst_ptr", fd]],
                                                        [
                                                            'if',
                                                            [
                                                                'and',
                                                                ['==', off, 40],
                                                                ['==', [load, i64, ['i64->ptr', sp], 8], 0],
                                                                ['==', [call, "rt_acr_upb_pinned", sh, fd], 0]
                                                            ],
                                                            ['set!', retire, ['or', retire, [call, "rt_acr_uring_forget_locked", sh, fd]]],
                                                            ['call-void', "rt_acr_uring_writer_left_locked", sh, cur]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['==', ['$x6', cur, 112], 8],
                                                    ['call-void', "rt_acr_udp_wait_cancelled", sh, [load, i64, ['i64->ptr', cur], 16]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', ['$x6', cur, 112], 3],
                                                    ['call-void', "rt_acr_upb_cancel_locked", sh, cur, res],
                                                    [progn, ['$x3', ['i64->ptr', cur], 48, res, 0, wh2], ['set!', wh2, cur]]
                                                ]
                                            ],
                                            ['set!', cur, nxt]
                                        ]
                                    ]
                                ],
                                ['call-void', "rt_spin_unlock", sh],
                                ['$x12', retire, ['call-void', "rt_acr_uring_retire", sh]],
                                ['$x12', wh2, ['call-void', "rt_acr_reactor_wake_list", wh2]]
                            ],
                            ['$x23', ws, 1]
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
            ['$x12', close_key, ['call-void', "rt_acr_reactor_cancel_where", 64, close_key, -9]]
        ],
        [
            routine,
            "rt_acr_reactor_cancel_key_fd",
            [['$x7', close_key, fd]],
            '->',
            nil,
            [attrs, noguard],
            ['$x13', close_key, [ret]],
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret]],
            [
                '$x9',
                [wp, [call, "rt_acr_reactor_fdwt_ptr", fd]],
                ['$x13', wp, [progn, ['call-void', "rt_acr_reactor_cancel_where", 64, close_key, -9], [ret]]],
                [
                    '$x8',
                    [
                        sp,
                        [call, "rt_acr_reactor_lock_home", fd],
                        rlk,
                        sp,
                        epfd,
                        ['load-acq', i64, ['i64->ptr', sp], 8],
                        whd,
                        ['+', sp, 24],
                        wake_head,
                        0,
                        hit,
                        0,
                        cur,
                        0
                    ],
                    ['set!', cur, [load, i64, ['i64->ptr', wp], 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            '$x9',
                            [nxt, ['$x6', cur, 120]],
                            [
                                '$x11',
                                ['or', ['==', ['$x6', cur, 64], close_key], ['==', ['$x6', cur, 80], close_key]],
                                ['call-void', "rt_acr_reactor_unlink_locked", whd, cur],
                                ['if', ['==', ['$x6', cur, 112], 2], ['call-void', "rt_acr_uring_writer_left_locked", sp, cur]],
                                [
                                    '$x12',
                                    ['and', ['$x6', cur, 112], 1],
                                    ['call-void', "rt_acr_uring_cancel_locked", sp, cur, -9],
                                    [
                                        progn,
                                        ['$x3', ['i64->ptr', cur], 48, -9, 0, wake_head],
                                        ['set!', wake_head, cur],
                                        ['$x13', ['$x6', cur, 112], ['set!', hit, 1]]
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
                    ['$x12', wake_head, ['call-void', "rt_acr_reactor_wake_list", wake_head]],
                    [fence],
                    [
                        '$x12',
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_k2n"]], 0],
                        ['call-void', "rt_acr_reactor_cancel_where", 64, close_key, -9]
                    ]
                ]
            ]
        ]
    ].

%% Emit actor cancellation, deadline expiry, edge caching and event dispatch.
% local
xa_acr_reactor_core_dispatch_routines() ->
    [[
        routine,
        "rt_acr_reactor_cancel_actor",
        [[act, i64]],
        '->',
        nil,
        [attrs, noguard],
        ['if', ['!=', act, 0], ['call-void', "rt_acr_reactor_cancel_where", 40, act, -4]]
    ], [
        routine,
        "rt_acr_reactor_expire",
        [['$x7', sb, now]],
        i64,
        [
            while,
            ['==', 1, 1],
            ['call-void', "rt_spin_lock", sb],
            [
                'let-mv',
                [[next, i64], [wake, i64]],
                [call, "rt_acr_reactor_expire_locked", sb, now, 0],
                ['call-void', "rt_spin_unlock", sb],
                ['$x12', wake, ['call-void', "rt_acr_reactor_wake_list", wake]],
                ['if', ['or', ['==', next, 0], ['>', next, now]], [ret, next]]
            ]
        ],
        [ret, 0]
    ], [
        routine,
        "rt_acr_reactor_cache_edge_locked",
        [['$x7', sp, rev, taken]],
        '->',
        nil,
        [attrs, noguard],
        [
            '$x12',
            ['and', rev, 8219],
            [
                '$x9',
                [e1, ['$x29', ['i64->ptr', sp], 4]],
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
                            ['$x12', ['and', rev, 8218], 2147483648, 0]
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
                    ['or', [zext, i64, [load, i32, ['i64->ptr', sp], 0]], ['$x13', taken, ['and', rev, 24], 0]],
                    ['and', ['and', rev, 5], ['xor', taken, -1]]
                ]
            ]
        ]
    ], [
        routine,
        "rt_acr_reactor_dispatch_locked",
        [['$x7', sb, ev_buf, n, wake0]],
        '->',
        [i64, i64],
        [attrs, noguard],
        [
            '$x8',
            [
                epfd,
                [load, i64, ['i64->ptr', sb], 8],
                whd,
                ['+', sb, 24],
                tbl,
                ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0],
                owner,
                [load, i64, ['i64->ptr', sb], 64],
                fast_sh,
                ['if', ['and', ['!=', owner, 0], ['==', [load, i64, ['i64->ptr', sb], 48], 0]], 1, 0]
            ],
            [
                '$x9',
                [w_ready, wake0, drain, 0, ep, ev_buf, i, 0],
                [
                    while,
                    ['<', i, n],
                    [
                        '$x8',
                        [
                            rev,
                            ['and', [zext, i64, [load, i32, ['i64->ptr', ep], 0]], 4294967295],
                            dat,
                            ['$x6', ep, ['if', ['==', ['arch-id'], 0], 4, 8]]
                        ],
                        [
                            '$x13',
                            dat,
                            ['set!', drain, 1],
                            [
                                '$x8',
                                [
                                    wfd,
                                    ['-', ['and', dat, 4294967295], 1],
                                    slot,
                                    ['if', ['u<', wfd, 1048576], ['+', tbl, [shl, wfd, 6]], 0],
                                    tag,
                                    ['$x13', slot, 0, ['and', ['load-acq', i64, ['i64->ptr', slot], 16], 65535]]
                                ],
                                [
                                    'if',
                                    ['and', ['>', dat, 0], ['>=', wfd, 0], ['==', tag, owner]],
                                    [
                                        '$x8',
                                        [
                                            egen,
                                            [shr, dat, 32],
                                            sp,
                                            slot,
                                            st,
                                            ['if', ['==', sp, 0], 0, [zext, i64, [load, i32, ['i64->ptr', sp], 0]]],
                                            et,
                                            ['and', st, 128],
                                            taken,
                                            0
                                        ],
                                        [
                                            'if',
                                            ['$x12', et, ['==', egen, [shr, st, 8]], ['>=', egen, 1073741824]],
                                            [
                                                '$x9',
                                                [
                                                    c2,
                                                    ['$x13', slot, ['$x6', whd, 0], [load, i64, ['i64->ptr', slot], 8]],
                                                    noff,
                                                    ['$x13', slot, 0, 120]
                                                ],
                                                [
                                                    '$x9',
                                                    [matched, 0],
                                                    [
                                                        while,
                                                        ['!=', c2, 0],
                                                        [
                                                            '$x9',
                                                            [n2, ['$x6', ['+', c2, noff], 0]],
                                                            [
                                                                'if',
                                                                ['and', ['==', ['$x6', c2, 16], wfd], ['==', ['$x6', c2, 112], 0], ['or', ['!=', et, 0], ['==', ['$x6', c2, 136], egen]]],
                                                                ['$x9', [em, ['$x6', c2, 24]], ['set!', matched, 1], ['$x11', ['or', ['!=', ['and', em, rev], 0], ['!=', ['and', rev, 24], 0], ['and', ['!=', ['and', em, 1], 0], ['!=', ['and', rev, 8192], 0]]], ['set!', taken, ['or', taken, em]], ['if', ['and', ['!=', slot, 0], ['!=', et, 0], ['!=', fast_sh, 0], ['==', ['$x6', c2, 88], 0]], ['$x8', [nxt, ['$x6', c2, 0], prv, ['$x6', c2, 8], fn, ['$x6', c2, 120], fp, ['$x6', c2, 128], 'rem', ['-', [load, i64, ['i64->ptr', sb], 32], 1]], ['$x12', prv, [store, i64, ['i64->ptr', prv], 0, nxt], [store, i64, ['i64->ptr', whd], 0, nxt]], ['$x12', nxt, [store, i64, ['i64->ptr', nxt], 8, prv]], ['if', ['!=', fp, 0], [store, i64, ['i64->ptr', fp], 120, fn], ['if', ['==', [load, i64, ['i64->ptr', slot], 8], c2], [store, i64, ['i64->ptr', slot], 8, fn]]], ['if', ['!=', fn, 0], [store, i64, ['i64->ptr', fn], 128, fp]], ['$x3', ['i64->ptr', c2], 8, 0, 120, 0, 128, 0], ['if', ['==', 'rem', 0], [progn, ['store-rel', i64, ['i64->ptr', sb], 80, 0], ['store-rel', i64, ['i64->ptr', sb], 40, 0]]], ['store-rel', i64, ['i64->ptr', sb], 32, 'rem']], ['call-void', "rt_acr_reactor_unlink_locked", whd, c2]], ['$x3', ['i64->ptr', c2], 48, rev, 0, w_ready], ['set!', w_ready, c2]]]
                                                            ],
                                                            ['set!', c2, n2]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['!=', et, 0], ['!=', ['and', rev, 8219], 0]],
                                                        [
                                                            '$x8',
                                                            [epp, ['+', slot, 4], e1, ['$x29', ['i64->ptr', epp], 0]],
                                                            [
                                                                'store-rel',
                                                                i32,
                                                                ['i64->ptr', epp],
                                                                0,
                                                                [trunc, i32, ['or', ['or', ['and', ['+', e1, 1], 2147483647], ['and', e1, 2147483648]], ['$x12', ['and', rev, 8218], 2147483648, 0]]]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        '$x12',
                                                        et,
                                                        [
                                                            store,
                                                            i32,
                                                            ['i64->ptr', sp],
                                                            0,
                                                            [
                                                                trunc,
                                                                i32,
                                                                ['or', ['or', st, ['$x13', taken, ['and', rev, 24], 0]], ['and', ['and', rev, 5], ['xor', taken, -1]]]
                                                            ]
                                                        ],
                                                        ['$x12', matched, ['call-void', "rt_acr_reactor_rearm_or_del_locked", whd, epfd, wfd]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['$x23', ep, ['if', ['==', ['arch-id'], 0], 12, 16]],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, w_ready, drain]
            ]
        ]
    ], [
        routine,
        "rt_acr_reactor_dispatch",
        [['$x7', sb, ev_buf, n]],
        i64,
        ['call-void', "rt_spin_lock", sb],
        [
            'let-mv',
            [[wake, i64], [info, i64]],
            [call, "rt_acr_reactor_dispatch_locked", sb, ev_buf, n, 0],
            ['call-void', "rt_spin_unlock", sb],
            ['$x12', wake, ['call-void', "rt_acr_reactor_wake_list", wake]],
            [ret, info]
        ]
    ]].

%% Emit the ensure step that allocates worker-integrated shards and their optional inline rings.
% local
xa_acr_reactor_ensure_worker_forms() ->
    [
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
                                    [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_r_env_workers"]], 18, def_wr, 1, 256]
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
        ]
    ].

%% Emit the ensure steps that create each fallback shard's epoll and eventfd, then spawn its reactor thread.
% local
xa_acr_reactor_ensure_thread_forms() ->
    [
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
        ]
    ].

%% Emit the dedicated reactor thread loop and lazy reactor initialization.
% local
xa_acr_reactor_core_ensure_routines() ->
    [[routine, "rt_acr_reactor_entry", [[sb, i64]], '->', nil, [attrs, noguard], ['let', [[epfd, i64, [load, i64, ['i64->ptr', sb], 8]], [ev_buf, i64, ['ptr->i64', [alloca, 1024]]], [ts, i64, ['ptr->i64', [alloca, 16]]], [need_drain, i64, 0], [spin, i64, 0], [rspin, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_rspin"]], 0]]], [while, ['==', 1, 1], [impl, ['acr-lib', ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_lib_stopping"]], 0], 0], [break]]]], ['if', ['!=', need_drain, 0], [progn, ['call-void', "rt_acr_reactor_evfd_drain", sb], ['set!', need_drain, 0]]], ['let*', [[next, i64, ['load-acq', i64, ['i64->ptr', sb], 32]], [now, i64, ['if', ['==', next, 0], 0, [call, "rt_acr_now_ns"]]]], ['if', ['and', ['!=', next, 0], ['or', ['<', now, 0], ['<=', next, now]]], ['set!', next, [call, "rt_acr_reactor_expire", sb, ['if', ['<', now, 0], 9223372036854775807, now]]]], ['let*', [[ns, i64, ['if', ['>', spin, 0], 0, [call, "rt_acr_reactor_timeout_ns", next, now]]], [n, i64, [call, "rt_acr_reactor_epoll_wait", epfd, ev_buf, ns, ts]]], ['if', ['and', ['<', n, 0], ['!=', n, -4]], [progn, [store, i64, ['i64->ptr', ts], 0, 0], [store, i64, ['i64->ptr', ts], 8, 1000000], ['sys-void', nanosleep, ts, 0]]], ['if', ['>', n, 0], [progn, ['set!', need_drain, ['and', [call, "rt_acr_reactor_dispatch", sb, ev_buf, n], 1]], ['set!', spin, rspin]], ['if', ['>', spin, 0], ['set!', spin, ['-', spin, 1]]]]]]]]], [routine, "rt_acr_reactor_ensure", nil, '->', nil, [attrs, noguard], ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret]], ['call-void', "rt_w2p_enter_multicore"], ['let', [[lk, i64, ['sym-addr', "acr_reactor_init_lock"]]], ['call-void', "rt_spin_lock", lk], ['if', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [progn, ['call-void', "rt_spin_unlock", lk], [ret]]], ['let*', [[uring_req, i64, [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_uring"]], 19, 0, 0, 1]], [explicit_n, i64, [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_reactors"]], 19, 0, 1, 16]], [sim_on, i64, ['if', ['or', ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_sim_seed"]], 0], 0], ['!=', [call, "rt_acr_parse_sim_seed"], 0]], 1, 0]], [inline_ring, i64, ['if', ['and', ['!=', uring_req, 0], ['==', explicit_n, 0], ['==', sim_on, 0]], [call, "rt_acr_uring_choose_mode"], 0]], [nshards, i64, ['if', ['!=', explicit_n, 0], explicit_n, ['if', ['and', ['!=', uring_req, 0], ['==', inline_ring, 0]], 4, 1]]]], ['if', ['==', inline_ring, 12801], [call, "rt_acr_upb_choose"]], ['let', [[shards, i64, [sys, mmap, 0, 4096, 3, 34, -1, 0]]], ['if', ['or', ['<=', shards, 0], ['u>', shards, -4096]], [progn, ['call-void', "rt_spin_unlock", lk], ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]], [ret]]], ['let', [[fst, i64, [sys, mmap, 0, 67108864, 3, 16418, -1, 0]]], ['if', ['or', ['<=', fst, 0], ['u>', fst, -4096]], [progn, ['sys-void', munmap, shards, 4096], ['call-void', "rt_spin_unlock", lk], ['call-void', "rt_fatal_str", [data, "acr_d_msg_reactor_init_err"]], [ret]]], [impl, ['linux-kernel', [call, "rt_acr_madvise", fst, 67108864, 15]], [portable, [progn]]], ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0, fst], ['let', [[rspin_n, i64, [call, "rt_acr_parse_env_u64", ['val->i64', [data, "acr_d_env_rspin"]], 23, 0, 0, 4096]]], ['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_rspin"]], 0, rspin_n]], (['let'] ++ [[[si, i64, 0], [ev_i, i64, ['ptr->i64', [alloca, 16]]]]] ++ xa_acr_reactor_ensure_thread_forms() ++ xa_acr_reactor_ensure_worker_forms() ++ [['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nshards"]], 0, nshards]] ++ [['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_shard_base"]], 0, shards]] ++ [['store-rel', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0, 1]] ++ [['call-void', "rt_spin_unlock", lk]])]]]]]].

%% Emit ring test counters, shard selection and the wait-fd entry points.
% local
xa_acr_reactor_core_wait_fd_routines() ->
    [
        [
            routine,
            "rt_acr_uring_test_stat",
            [[which, i64]],
            i64,
            ['$x16', ['==', which, 5], "rt_acr_uring_probe_multi"],
            ['$x14', ['==', which, 8], ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_eexist"]], 0]],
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
                '$x9',
                [
                    ws,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0],
                    nw,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0],
                    i,
                    0,
                    n,
                    0
                ],
                [
                    while,
                    ['and', ['!=', ws, 0], ['<', i, nw]],
                    [
                        '$x9',
                        [sb, ['+', ws, [shl, i, 7]]],
                        ['call-void', "rt_spin_lock", sb],
                        [
                            'let',
                            [[r, i64, [load, i64, ['i64->ptr', sb], 48]]],
                            [
                                '$x12',
                                r,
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
                                            '$x23',
                                            n,
                                            [
                                                '$x6',
                                                r,
                                                [
                                                    'if',
                                                    ['==', which, 12],
                                                    264,
                                                    ['if', ['==', which, 13], 312, ['+', 248, [shl, ['-', which, 9], 3]]]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['>=', which, 4],
                                            [
                                                '$x9',
                                                [sp, ['$x6', r, 184]],
                                                [
                                                    while,
                                                    ['!=', sp, 0],
                                                    ['$x15', ['or', ['==', which, 4], ['!=', ['$x6', sp, 56], 0]], n, ['+', n, 1]],
                                                    ['set!', sp, ['$x6', sp, 40]]
                                                ]
                                            ],
                                            ['$x23', n, ['$x13', which, 1, ['$x6', r, ['+', 184, [shl, which, 3]]]]]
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
            i64,
            ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0], [ret, 0]],
            [
                '$x9',
                [
                    base,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_shard_base"]], 0],
                    ns,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nshards"]], 0],
                    i,
                    0,
                    n,
                    0
                ],
                [
                    while,
                    ['<', i, ns],
                    ['$x12', ['load-acq', i64, ['i64->ptr', ['+', base, [shl, i, 7]]], 40], ['set!', n, ['+', n, 1]]],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    '$x9',
                    [
                        ws,
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0],
                        nw,
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_nwshards"]], 0]
                    ],
                    ['set!', i, 0],
                    [
                        while,
                        ['and', ['!=', ws, 0], ['<', i, nw]],
                        ['$x12', ['load-acq', i64, ['i64->ptr', ['+', ws, [shl, i, 7]]], 48], ['set!', n, ['+', n, 1]]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wait_fd_key",
            [['$x7', fd, events_mask, timeout_ms, close_key]],
            i64,
            ['if', ['<', fd, 0], [ret, -9]],
            [
                '$x13',
                timeout_ms,
                [
                    'let',
                    [[pfd, ptr, [alloca, 8]], [ts, ptr, [alloca, 16]]],
                    [store, i32, pfd, 0, [trunc, i32, fd]],
                    [store, i16, pfd, 4, [trunc, i16, events_mask]],
                    [store, i16, pfd, 6, [trunc, i16, 0]],
                    ['$x3', ts, 0, 0, 8, 0],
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
                        [[now, i64, [call, "rt_acr_now_ns"]]],
                        ['if', ['<', now, 0], [ret, now]],
                        [
                            '$x9',
                            [tc, ['if', ['>', timeout_ms, 86400000], 86400000, timeout_ms]],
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
            [['$x7', fd, events_mask, dl_ns, close_key]],
            i64,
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
            [['$x7', fd, events_mask, dl_ns, close_key, dtok]],
            i64,
            ['if', ['<', fd, 0], [ret, -9]],
            [
                tailcall,
                "rt_acr_reactor_wait_impl",
                fd,
                events_mask,
                ['if', ['<', dl_ns, 0], 0, dl_ns],
                close_key,
                0,
                ['$x20', 1, dtok, 1]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wait_fd_rel",
            [['$x7', fd, events_mask, rel_p, close_key, dtok]],
            i64,
            ['if', ['<', fd, 0], [ret, -9]],
            [
                tailcall,
                "rt_acr_reactor_wait_impl",
                fd,
                events_mask,
                ['-', 0, rel_p],
                close_key,
                0,
                ['$x20', 1, dtok, 1]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_wait_op",
            [['$x7', fd, events_mask, deadline, tmo_ms, close_key, key2]],
            '->',
            [i64, i64],
            [attrs, noguard],
            ['if', ['<', fd, 0], [ret, -9, deadline]],
            [
                'if',
                ['<', tmo_ms, 0],
                [
                    '$x9',
                    [r0, [call, "rt_acr_reactor_wait_impl", fd, events_mask, 0, close_key, key2, 1]],
                    [ret, r0, deadline]
                ]
            ],
            [
                'let-mv',
                [[d2, i64], [w2, i64]],
                [call, "rt_acr_net_wait_dl", deadline, tmo_ms],
                ['if', ['<', w2, 0], [ret, 0, deadline]],
                [
                    '$x9',
                    [r2, [call, "rt_acr_reactor_wait_impl", fd, events_mask, w2, close_key, key2, 1]],
                    [ret, r2, d2]
                ]
            ]
        ]
    ].

%% Emit epoll waiter linking, the wait core and waiter publication.
% local
xa_acr_reactor_core_publish_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_epoll_link_locked",
            [['$x7', sb, w, persist]],
            i64,
            [
                '$x11',
                ['<', [load, i64, ['i64->ptr', w], 16], 0],
                ['call-void', "rt_acr_reactor_link_locked", ['+', sb, 24], w],
                [ret, 0]
            ],
            [
                '$x8',
                [
                    epfd,
                    [load, i64, ['i64->ptr', sb], 8],
                    whd,
                    ['+', sb, 24],
                    fd,
                    [load, i64, ['i64->ptr', w], 16],
                    events,
                    [load, i64, ['i64->ptr', w], 24],
                    ev,
                    ['ptr->i64', [alloca, 16]]
                ],
                [
                    'if',
                    ['or', ['!=', persist, 0], ['!=', [call, "rt_acr_reactor_fd_et_locked", fd], 0]],
                    [
                        '$x8',
                        [
                            fdst,
                            ['if', ['u<', fd, 1048576], ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0], 0],
                            sp,
                            ['if', ['!=', fdst, 0], ['+', fdst, [shl, fd, 6]], 0],
                            st,
                            ['if', ['==', sp, 0], 0, [zext, i64, [load, i32, ['i64->ptr', sp], 0]]]
                        ],
                        ['if', ['==', sp, 0], [ret, -9]],
                        [
                            '$x13',
                            ['and', st, 128],
                            [
                                '$x8',
                                [g1, ['and', ['+', [shr, st, 8], 1], 16777215], gen, ['if', ['==', g1, 0], 1, g1]],
                                ['call-void', "rt_acr_reactor_pack_ev", ev, 2147491847, ['$x28', gen, 32, ['+', fd, 1]]],
                                [
                                    '$x9',
                                    [rc, [call, "rt_acr_sys_epoll_ctl", epfd, 1, fd, ev]],
                                    ['$x15', ['==', rc, -17], rc, [call, "rt_acr_sys_epoll_ctl", epfd, 3, fd, ev]],
                                    ['if', ['<', rc, 0], [ret, rc]]
                                ],
                                [
                                    'store-rel',
                                    i32,
                                    ['i64->ptr', sp],
                                    4,
                                    [trunc, i32, ['and', ['+', ['$x29', ['i64->ptr', sp], 4], 1], 2147483647]]
                                ],
                                ['set!', st, ['or', [shl, gen, 8], ['or', 128, ['and', st, 32]]]],
                                [store, i32, ['i64->ptr', sp], 0, [trunc, i32, st]]
                            ]
                        ],
                        [
                            '$x8',
                            [mask, ['or', ['and', events, 5], 24], ready, ['and', st, mask]],
                            [
                                '$x11',
                                ['!=', ready, 0],
                                [store, i32, ['i64->ptr', sp], 0, [trunc, i32, ['and', st, ['xor', mask, -1]]]],
                                [ret, ready]
                            ]
                        ],
                        [
                            '$x9',
                            [
                                old_hd,
                                ['$x6', whd, 0],
                                fh,
                                [load, i64, ['i64->ptr', sp], 8],
                                owner,
                                [load, i64, ['i64->ptr', sb], 64]
                            ],
                            ['$x3', ['i64->ptr', w], 0, old_hd, 8, 0],
                            ['if', ['!=', old_hd, 0], [store, i64, ['i64->ptr', old_hd], 8, w]],
                            [store, i64, ['i64->ptr', whd], 0, w],
                            ['$x3', ['i64->ptr', w], 120, fh, 128, 0],
                            ['if', ['!=', fh, 0], [store, i64, ['i64->ptr', fh], 128, w]],
                            [store, i64, ['i64->ptr', sp], 8, w],
                            [
                                '$x12',
                                owner,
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
                        '$x9',
                        [comb, events, gen, 0],
                        [
                            'let-mv',
                            [[s0, i64], [noff, i64]],
                            [call, "rt_acr_reactor_fd_iter", whd, fd],
                            [
                                '$x9',
                                [scan, s0],
                                [
                                    while,
                                    ['!=', scan, 0],
                                    [
                                        '$x11',
                                        ['and', ['==', [load, i64, ['i64->ptr', scan], 16], fd], ['==', ['$x6', scan, 112], 0]],
                                        ['$x10', comb, ['or', comb, ['$x6', scan, 24]], gen, ['$x6', scan, 136]]
                                    ],
                                    ['set!', scan, ['$x6', ['+', scan, noff], 0]]
                                ]
                            ]
                        ],
                        [
                            '$x13',
                            gen,
                            [
                                progn,
                                ['set!', gen, ['or', ['and', ['+', ['$x6', sb, 120], 1], 1073741823], 1073741824]],
                                [store, i64, ['i64->ptr', sb], 120, gen]
                            ]
                        ],
                        [store, i64, ['i64->ptr', w], 136, gen],
                        [
                            'call-void',
                            "rt_acr_reactor_pack_ev",
                            ev,
                            ['or', comb, 1073741824],
                            ['$x28', gen, 32, ['+', fd, 1]]
                        ],
                        [
                            '$x9',
                            [rc, [call, "rt_acr_sys_epoll_ctl", epfd, 1, fd, ev]],
                            ['$x15', ['==', rc, -17], rc, [call, "rt_acr_sys_epoll_ctl", epfd, 3, fd, ev]],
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
            [['$x7', fd, events_mask, dl0, close_key, key2, persist]],
            i64,
            ['$x13', key2, [tailcall, "rt_acr_reactor_wait_park", fd, events_mask, dl0, close_key, 0, persist]],
            [xadd, i64, ['i64->ptr', ['sym-addr', "acr_reactor_k2n"]], 0, 1],
            [fence],
            [
                '$x9',
                [r, [call, "rt_acr_reactor_wait_park", fd, events_mask, dl0, close_key, key2, persist]],
                [xadd, i64, ['i64->ptr', ['sym-addr', "acr_reactor_k2n"]], 0, -1],
                [ret, r]
            ]
        ],
        [
            routine,
            "rt_acr_reactor_publish_wait",
            [['$x7', sb, owner, dl, on_ring]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [earlier, 0, kick, 0, target, 0, mode, 0, wake_peer, 0],
                [
                    '$x8',
                    [
                        cw,
                        ['$x13', owner, 0, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]],
                        local,
                        ['if', ['and', ['!=', cw, 0], ['==', ['+', [load, i64, ['i64->ptr', cw], 72], 1], owner]], 1, 0]
                    ],
                    [
                        '$x12',
                        dl,
                        [
                            'let*',
                            [[hint, ptr, ['i64->ptr', ['+', sb, ['$x13', owner, 32, 40]]]], [old, i64, [load, i64, hint, 0]]],
                            [
                                '$x11',
                                ['or', ['==', old, 0], ['<', dl, old]],
                                ['set!', earlier, 1],
                                [
                                    'if',
                                    ['or', ['==', owner, 0], ['!=', local, 0]],
                                    ['store-rel', i64, hint, 0, dl],
                                    [xchg, i64, hint, 0, dl]
                                ]
                            ]
                        ]
                    ],
                    [
                        '$x13',
                        owner,
                        ['set!', kick, ['$x13', on_ring, earlier, 0]],
                        [
                            '$x13',
                            local,
                            [
                                'let',
                                [[warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]]],
                                [
                                    '$x12',
                                    warr,
                                    [
                                        progn,
                                        ['set!', target, ['+', warr, ['*', ['-', owner, 1], 192]]],
                                        ['store-rel', i64, ['i64->ptr', sb], 80, ['or', [load, i64, ['i64->ptr', sb], 80], 1]],
                                        ['set!', wake_peer, 1],
                                        [
                                            '$x9',
                                            [sleep_mode, ['load-acq', i64, ['i64->ptr', target], 176]],
                                            [
                                                'if',
                                                ['==', sleep_mode, 1],
                                                ['set!', mode, [call, "rt_acr_claim_worker_wake_ex", target]],
                                                ['$x15', ['==', sleep_mode, 2], kick, ['or', earlier, ['if', ['==', on_ring, 3], 1, 0]]]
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
                    '$x11',
                    ['!=', wake_peer, 0],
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
                ],
                [
                    impl,
                    [apple, ['$x12', kick, ['call-void', "rt_acr_kqueue_wake", [load, i64, ['i64->ptr', sb], 8]]]],
                    [portable, ['$x12', kick, ['call-void', "rt_acr_uring_kick", sb]]]
                ]
            ]
        ]
    ].

%% Return Alien-S v2 routines shared by the sharded reactor threads.
xa_acr_reactor_core_routines() ->
    xa_air_rt_w1n_expand_list(
        xa_acr_reactor_concat(
            [
                xa_acr_reactor_core_shard_routines(),
                xa_acr_reactor_core_route_routines(),
                xa_acr_reactor_core_heap_routines(),
                xa_acr_reactor_core_link_routines(),
                xa_acr_reactor_core_fdst_routines(),
                xa_acr_reactor_core_repoll_routines(),
                xa_acr_reactor_core_poll_routines(),
                xa_acr_reactor_core_stalled_routines(),
                xa_acr_reactor_core_steal_routines(),
                xa_acr_reactor_core_cancel_routines(),
                xa_acr_reactor_core_dispatch_routines(),
                xa_acr_reactor_core_ensure_routines(),
                xa_acr_reactor_core_wait_fd_routines(),
                xa_acr_reactor_core_publish_routines()
            ]
        ),
        nil,
        xa_air_rt_w1n_stmpl(),
        nil
    ).

%% Return the stack-pinned reactor wait_park routine (kept under the 150 LOC function cap).
% local
xa_acr_reactor_wait_park_routines() ->
    [[routine, "rt_acr_reactor_wait_park", [['$x7', fd, events_mask, dl0, close_key, key2, persist0]], i64, [
        'if',
        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0],
        ['call-void', "rt_acr_reactor_ensure"]
    ], [
        '$x8',
        [
            persist,
            ['and', persist0, 1],
            dtok,
            [shr, persist0, 1],
            rel_p,
            ['if', ['<', dl0, 0], ['-', 0, dl0], 0],
            tns,
            ['$x12', rel_p, ['$x6', rel_p, 0], 0],
            act0,
            [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122888]], 0],
            act,
            ['if', ['!=', act0, 0], act0, [call, "rt_acr_current_actor"]],
            dl,
            ['if', ['<=', dl0, 0], 0, dl0],
            sb,
            [call, "rt_acr_reactor_lock_route", fd, persist],
            owner,
            [load, i64, ['i64->ptr', sb], 64],
            whd,
            ['+', sb, 24],
            w,
            ['ptr->i64', [alloca, 152]]
        ],
        ['$x12', rel_p, [store, i64, ['i64->ptr', rel_p], 0, 0]],
        [
            '$x11',
            ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2],
            ['call-void', "rt_spin_unlock", sb],
            ['call-void', "rt_acr_tcp_fd_unpin_cur"],
            [ret, -4]
        ],
        [
            '$x12',
            close_key,
            [
                '$x9',
                [ux_bit, [shl, 1, 62]],
                [
                    '$x13',
                    ['and', close_key, ux_bit],
                    [
                        '$x11',
                        [
                            'or',
                            ['<', close_key, 1048577],
                            ['u>', close_key, 1152921504606846976],
                            ['==', [call, "rt_acr_tcp_fd_live_p", ['-', close_key, 1]], 0]
                        ],
                        ['call-void', "rt_spin_unlock", sb],
                        ['call-void', "rt_acr_tcp_fd_unpin_cur"],
                        [ret, -9]
                    ],
                    [
                        '$x9',
                        [uh, ['-', ['and', close_key, ['-', ux_bit, 1]], 1]],
                        [
                            '$x11',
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
                            ['call-void', "rt_spin_unlock", sb],
                            ['call-void', "rt_acr_tcp_fd_unpin_cur"],
                            [ret, -9]
                        ]
                    ]
                ]
            ]
        ],
        [
            '$x11',
            [
                'and',
                ['!=', key2, 0],
                [
                    'or',
                    ['<', key2, 1048577],
                    ['u>', key2, 1152921504606846976],
                    ['==', [call, "rt_acr_tcp_fd_live_p", ['-', key2, 1]], 0]
                ]
            ],
            ['call-void', "rt_spin_unlock", sb],
            ['call-void', "rt_acr_tcp_fd_unpin_cur"],
            [ret, -9]
        ],
        [
            '$x12',
            dtok,
            [
                '$x8',
                [
                    fdst_d,
                    ['if', ['u<', fd, 1048576], ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0], 0],
                    epp,
                    ['$x12', fdst_d, ['$x40', fdst_d, 4, [shl, fd, 6]], 0]
                ],
                [
                    '$x11',
                    ['or', ['==', epp, 0], ['!=', ['$x29', ['i64->ptr', epp], 0], ['-', dtok, 1]]],
                    ['call-void', "rt_spin_unlock", sb],
                    ['call-void', "rt_acr_tcp_fd_unpin_cur"],
                    [ret, 1]
                ]
            ]
        ],
        [store, i64, ['i64->ptr', w], 144, 0],
        [
            '$x9',
            [defer_rel, 0],
            [
                '$x12',
                rel_p,
                [
                    'let',
                    [[cw, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]]],
                    [
                        'if',
                        ['and', ['!=', owner, 0], ['!=', cw, 0], ['==', ['+', [load, i64, ['i64->ptr', cw], 72], 1], owner]],
                        [
                            progn,
                            ['set!', dl, 1],
                            [store, i64, ['i64->ptr', w], 144, tns],
                            [
                                'if',
                                [
                                    'and',
                                    ['or', ['==', [load, i64, ['i64->ptr', sb], 48], 0], ['==', events_mask, 1]],
                                    ['>=', tns, 50000000]
                                ],
                                [
                                    'let',
                                    [[stc, i64, [load, i64, ['i64->ptr', cw], 48]]],
                                    ['set!', defer_rel, 1],
                                    [
                                        'if',
                                        ['==', [load, i64, ['i64->ptr', ['+', stc, 127512]], 0], 0],
                                        [
                                            'let',
                                            [[ln, i64, [load, i64, ['i64->ptr', ['+', stc, 126464]], 0]]],
                                            [store, i64, ['i64->ptr', ['+', stc, 127512]], 0, ['if', ['>', ln, 0], ln, 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[now, i64, [call, "rt_acr_now_ns"]]],
                            [
                                '$x11',
                                ['<', now, 0],
                                ['call-void', "rt_spin_unlock", sb],
                                ['call-void', "rt_acr_tcp_fd_unpin_cur"],
                                [ret, 0]
                            ],
                            ['set!', dl, ['+', now, tns]]
                        ]
                    ]
                ]
            ],
            [
                '$x3',
                ['i64->ptr', w],
                16,
                fd,
                24,
                events_mask,
                32,
                ['$x12', defer_rel, 0, dl],
                40,
                act,
                48,
                0,
                56,
                0,
                64,
                close_key,
                72,
                0,
                80,
                key2,
                88,
                0,
                104,
                0
            ],
            ['store-rel', i64, ['i64->ptr', act], 216, 0],
            [
                '$x11',
                ['and', ['!=', dl, 0], ['==', defer_rel, 0], ['<', [call, "rt_acr_reactor_heap_push", sb, w], 0]],
                ['call-void', "rt_spin_unlock", sb],
                ['call-void', "rt_acr_tcp_fd_unpin_cur"],
                [ret, -12]
            ],
            [
                '$x8',
                [
                    ring,
                    ['if', ['and', ['!=', owner, 0], ['!=', persist, 0]], [load, i64, ['i64->ptr', sb], 48], 0],
                    sp,
                    ['if', ['and', ['!=', ring, 0], ['u<', fd, 65536]], [call, "rt_acr_reactor_fdst_ptr", fd], 0],
                    on_ring,
                    ['if', ['and', ['==', owner, 0], ['!=', persist, 0], ['!=', ['$x6', sb, 40], 0]], 1, 0]
                ],
                [
                    '$x12',
                    sp,
                    [
                        '$x8',
                        [
                            st,
                            [zext, i64, [load, i32, ['i64->ptr', sp], 0]],
                            mask,
                            ['or', ['and', events_mask, 5], 24],
                            ready,
                            ['and', st, mask]
                        ],
                        [
                            '$x13',
                            ['and', st, 128],
                            [
                                progn,
                                [
                                    '$x11',
                                    ['!=', ready, 0],
                                    [store, i32, ['i64->ptr', sp], 0, [trunc, i32, ['and', st, ['xor', mask, -1]]]],
                                    ['call-void', "rt_acr_reactor_heap_remove", sb, w],
                                    ['call-void', "rt_spin_unlock", sb],
                                    ['call-void', "rt_acr_tcp_fd_unpin_cur"],
                                    [ret, ready]
                                ],
                                [
                                    '$x9',
                                    [out, ['and', events_mask, 4]],
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', [load, i64, ['i64->ptr', sp], 24], 0],
                                            ['or', ['==', out, 0], ['!=', ['$x6', sp, 56], 0]]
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
                    '$x12',
                    on_ring,
                    [
                        progn,
                        ['call-void', "rt_acr_reactor_link_locked", whd, w],
                        ['if', ['==', on_ring, 1], ['call-void', "rt_acr_uring_queue_locked", sb, w]]
                    ],
                    [
                        '$x9',
                        [rc, [call, "rt_acr_reactor_epoll_link_locked", sb, w, persist]],
                        [
                            '$x12',
                            rc,
                            [
                                progn,
                                ['$x13', defer_rel, ['call-void', "rt_acr_reactor_heap_remove", sb, w]],
                                ['call-void', "rt_spin_unlock", sb],
                                ['call-void', "rt_acr_tcp_fd_unpin_cur"],
                                [ret, rc]
                            ]
                        ]
                    ]
                ],
                [
                    '$x12',
                    defer_rel,
                    [
                        progn,
                        [
                            '$x13',
                            ['and', [load, i64, ['i64->ptr', sb], 80], 2],
                            ['store-rel', i64, ['i64->ptr', sb], 80, ['or', [load, i64, ['i64->ptr', sb], 80], 2]]
                        ],
                        ['store-rel', i64, ['i64->ptr', sb], 0, 0]
                    ],
                    ['call-void', "rt_acr_reactor_publish_wait", sb, owner, dl, on_ring]
                ]
            ],
            [
                '$x9',
                [pins_u, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_pins_raw"]], 0]],
                [
                    '$x12',
                    pins_u,
                    [
                        '$x9',
                        [cw_u, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]],
                        ['$x12', cw_u, ['store-rel', i64, ['i64->ptr', ['+', pins_u, [shl, ['$x6', cw_u, 72], 6]]], 0, 0]]
                    ]
                ]
            ],
            ['call-void', "rt_acr_park_wait_io", act],
            [
                while,
                ['==', ['load-acq', i64, ['i64->ptr', w], 56], 0],
                ['call-void', "rt_acr_park_wait_io", act]
            ],
            [
                '$x12',
                rel_p,
                [
                    store,
                    i64,
                    ['i64->ptr', rel_p],
                    0,
                    ['$x13', [load, i64, ['i64->ptr', w], 144], [load, i64, ['i64->ptr', w], 32], 0]
                ]
            ],
            [ret, [load, i64, ['i64->ptr', w], 48]]
        ]
    ]]].

%% Return the dedicated worker-local ET deferred EPOLLIN fast path for rt_acr_tcp_read_pinned.
% local
xa_acr_reactor_wait_park_fast_routines() ->
    [[routine, "rt_acr_reactor_wait_park_fast", [[fd, i64], [th, i64], [tslot, i64], [relp, i64], [cw, i64], [dtok, i64]], '->', [i64], [attrs, noguard], ['let*', [[fdst, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]], [shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]], [wid, i64, [load, i64, ['i64->ptr', cw], 72]], [want, i64, ['+', wid, 1]], [sp, i64, ['if', ['!=', fdst, 0], ['+', fdst, [shl, fd, 6]], 0]]], ['if', ['or', ['==', sp, 0], ['==', shs, 0], ['!=', ['load-acq', i64, ['i64->ptr', sp], 16], want]], [tailcall, "rt_acr_reactor_wait_park", fd, 1, ['-', 0, relp], ['+', th, 1], 0, ['or', 1, [shl, dtok, 1]]]], ['let', [[sb, i64, ['+', shs, [shl, wid, 7]]], [w, i64, ['ptr->i64', [alloca, 152]]], [tns, i64, [load, i64, ['i64->ptr', relp], 0]], [act, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122888]], 0]], [pins_u, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_pins_raw"]], 0]]], ['let', [[wp0, ptr, ['i64->ptr', w]]], [store, i64, wp0, 8, 0], [store, i64, wp0, 16, fd], [store, i64, wp0, 24, 1], [store, i64, wp0, 32, 0], [store, i64, wp0, 40, act], [store, i64, wp0, 48, 0], [store, i64, wp0, 56, 0], [store, i64, wp0, 64, ['+', th, 1]], [store, i64, wp0, 72, 0], [store, i64, wp0, 80, 0], [store, i64, wp0, 88, 0], [store, i64, wp0, 104, 0], [store, i64, wp0, 112, 0], [store, i64, wp0, 128, 0], [store, i64, wp0, 144, tns]], ['if', ['!=', [xchg, i64, ['i64->ptr', sb], 0, 1], 0], ['call-void', "rt_spin_lock", sb]], ['let', [[st, i64, [zext, i64, [load, i32, ['i64->ptr', sp], 0]]]], ['if', ['or', ['!=', ['load-acq', i64, ['i64->ptr', sp], 16], want], ['!=', [load, i64, ['i64->ptr', sb], 48], 0], ['==', ['and', st, 128], 0]], [progn, ['store-rel', i64, ['i64->ptr', sb], 0, 0], [tailcall, "rt_acr_reactor_wait_park", fd, 1, ['-', 0, relp], ['+', th, 1], 0, ['or', 1, [shl, dtok, 1]]]]], ['let', [[ps_u, i64, ['if', ['!=', pins_u, 0], ['+', pins_u, [shl, wid, 6]], 0]]], [store, i64, ['i64->ptr', relp], 0, 0], ['if', ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2], [progn, ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['if', ['!=', ps_u, 0], ['store-rel', i64, ['i64->ptr', ps_u], 0, 0]], [ret, -4]]], ['let', [[sth, i64, ['load-acq', i64, ['i64->ptr', tslot], 8]], [genh, i64, ['load-acq', i64, ['i64->ptr', tslot], 0]]], ['if', ['or', ['==', ['and', sth, 2097151], 0], ['!=', ['and', sth, 2097152], 0], ['!=', genh, [shr, th, 20]]], [progn, ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['if', ['!=', ps_u, 0], ['store-rel', i64, ['i64->ptr', ps_u], 0, 0]], [ret, -9]]]], ['if', ['and', ['!=', dtok, 0], ['!=', [zext, i64, [load, i32, ['i64->ptr', sp], 4]], ['-', dtok, 1]]], [progn, ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['if', ['!=', ps_u, 0], ['store-rel', i64, ['i64->ptr', ps_u], 0, 0]], [ret, 1]]], ['let', [[ready, i64, ['and', st, 25]]], ['if', ['!=', ready, 0], [progn, [store, i32, ['i64->ptr', sp], 0, [trunc, i32, ['and', st, -26]]], ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['if', ['!=', ps_u, 0], ['store-rel', i64, ['i64->ptr', ps_u], 0, 0]], [ret, ready]]]], ['let', [[wp, ptr, ['i64->ptr', w]], [old_hd, i64, [load, i64, ['i64->ptr', sb], 24]], [fh, i64, [load, i64, ['i64->ptr', sp], 8]]], [store, i64, wp, 0, old_hd], [store, i64, wp, 120, fh], ['store-rel', i64, ['i64->ptr', act], 216, 0], ['if', ['!=', old_hd, 0], [store, i64, ['i64->ptr', old_hd], 8, w]], [store, i64, ['i64->ptr', sb], 24, w], ['if', ['!=', fh, 0], [store, i64, ['i64->ptr', fh], 128, w]], [store, i64, ['i64->ptr', sp], 8, w], ['store-rel', i64, ['i64->ptr', sb], 32, ['+', [load, i64, ['i64->ptr', sb], 32], 1]]], ['let', [[sbf, i64, [load, i64, ['i64->ptr', sb], 80]]], ['if', ['==', ['and', sbf, 2], 0], ['let', [[stc, i64, [load, i64, ['i64->ptr', cw], 48]]], ['if', ['==', [load, i64, ['i64->ptr', ['+', stc, 127512]], 0], 0], ['let', [[ln, i64, [load, i64, ['i64->ptr', ['+', stc, 126464]], 0]]], [store, i64, ['i64->ptr', ['+', stc, 127512]], 0, ['if', ['>', ln, 0], ln, 1]]]], ['store-rel', i64, ['i64->ptr', sb], 80, ['or', sbf, 2]]]]], ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['if', ['!=', ps_u, 0], ['store-rel', i64, ['i64->ptr', ps_u], 0, 0]], xa_acr_links_io_fast_handoff_form(127), [while, ['==', ['load-acq', i64, ['i64->ptr', w], 56], 0], ['call-void', "rt_acr_park_wait_io", act]], [store, i64, ['i64->ptr', relp], 0, ['if', ['==', [load, i64, ['i64->ptr', w], 144], 0], [load, i64, ['i64->ptr', w], 32], 0]], [ret, [load, i64, ['i64->ptr', w], 48]]]]]]]].

%% Return the public wait-fd wrapper routines (placed right after rt_acr_reactor_wait_park in forms order).
% local
xa_acr_reactor_wait_entry_routines() ->
    [
        [
            routine,
            "rt_acr_reactor_wait_fd",
            [['$x7', fd, events_mask, timeout_ms]],
            i64,
            [tailcall, "rt_acr_reactor_wait_fd_key", fd, events_mask, timeout_ms, 0]
        ],
        [
            routine,
            "rt_acr_epoll_wait_fd",
            [['$x7', fd, events, timeout_ms]],
            i64,
            [tailcall, "rt_acr_reactor_wait_fd", fd, events, timeout_ms]
        ]
    ].

%% Return the reactor park and wait-fd routines in exact signature order.
xa_acr_reactor_wait_routines() ->
    xa_air_rt_w1n_expand_list(
        xa_acr_reactor_concat(
            [
                xa_acr_reactor_wait_park_routines(),
                xa_acr_reactor_wait_park_fast_routines(),
                xa_acr_reactor_wait_entry_routines()
            ]
        ),
        nil,
        xa_air_rt_w1n_stmpl(),
        nil
    ).

%% Install opt-in shutdown signal handlers and consume their bits from a cooperative timer wait.
xa_acr_reactor_signal_routines() ->
    [
        [
            routine,
            "rt_acr_signal_record",
            [[raw_sig, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [sig, i64, [zext, i64, [trunc, i32, raw_sig]]],
                    [p, ptr, ['i64->ptr', ['sym-addr', "acr_shutdown_pending"]]],
                    [bit, i64, ['if', ['==', sig, 2], 1, 2]]
                ],
                ['if', ['and', ['!=', sig, 2], ['!=', sig, 15]], [ret]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[old, i64, ['load-acq', i64, p, 0]]],
                        ['let-mv', [['_seen', i64], [ok, b1]], [cas, i64, p, 0, old, ['or', old, bit]], ['if', ok, [ret]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_signal_arm",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 1],
            [impl, ['acr-lib', [ret, [nil]]], [portable, [progn]]],
            [
                'let*',
                [[lk, i64, ['sym-addr', "acr_shutdown_lock"]], [armed, i64, ['sym-addr', "acr_shutdown_armed"]]],
                ['if', ['!=', ['load-acq', i64, ['i64->ptr', armed], 0], 0], [ret, ['$alien:sym:true']]],
                ['call-void', "rt_spin_lock", lk],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', armed], 0], 0],
                    [
                        'let',
                        [[sa, ptr, [alloca, 32]], [old, ptr, [alloca, 32]]],
                        [store, i64, sa, 0, ['sym-addr', "rt_acr_signal_record"]],
                        [store, i64, sa, 8, 268435456],
                        [store, i64, sa, 16, 0],
                        [store, i64, sa, 24, 16386],
                        [
                            impl,
                            [apple, [progn]],
                            [
                                'x86-64',
                                [store, i64, sa, 8, 335544320],
                                [store, i64, sa, 16, ['sym-addr', "rt_acr_signal_return"]]
                            ],
                            [portable, [progn]]
                        ],
                        [
                            'if',
                            ['>=', [sys, rt_sigaction, 15, ['ptr->i64', sa], ['ptr->i64', old], 8], 0],
                            [
                                'if',
                                ['>=', [sys, rt_sigaction, 2, ['ptr->i64', sa], 0, 8], 0],
                                ['store-rel', i64, ['i64->ptr', armed], 0, 1],
                                ['sys-void', rt_sigaction, 15, ['ptr->i64', old], 0, 8]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_spin_unlock", lk],
                [ret, ['if', ['!=', ['load-acq', i64, ['i64->ptr', armed], 0], 0], ['$alien:sym:true'], [nil]]]
            ]
        ],
        [
            routine,
            "rt_acr_signal_take",
            nil,
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[p, ptr, ['i64->ptr', ['sym-addr', "acr_shutdown_pending"]]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let*',
                        [[old, i64, ['load-acq', i64, p, 0]], [bit, i64, ['if', ['!=', ['and', old, 1], 0], 1, 2]]],
                        ['if', ['==', old, 0], [ret, [nil]]],
                        [
                            'let-mv',
                            [['_seen', i64], [ok, b1]],
                            [cas, i64, p, 0, old, ['xor', old, bit]],
                            ['if', ok, [ret, ['fix-word', ['if', ['==', bit, 1], 16, 120]]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_signal_wait",
            [[ms, val]],
            '->',
            [val],
            [
                'let',
                [[timeout, i64, [call, "rt_val_to_raw_i64", ms]]],
                ['if', ['==', ['val->i64', [call, "rt_acr_signal_arm"]], ['val->i64', [nil]]], [ret, [nil]]],
                [
                    'let',
                    [[first, val, [call, "rt_acr_signal_take"]]],
                    ['if', ['or', ['!=', ['val->i64', first], ['val->i64', [nil]]], ['==', timeout, 0]], [ret, first]]
                ],
                [
                    'let',
                    [[now, i64, [call, "rt_acr_now_ns"]], [cap, i64, 9223372036854775807]],
                    ['if', ['<', now, 0], [ret, [nil]]],
                    [
                        'let*',
                        [
                            [
                                ns,
                                i64,
                                ['if', ['or', ['<', timeout, 0], ['>', timeout, 9223372036854]], cap, ['*', timeout, 1000000]]
                            ],
                            [dl, i64, ['if', ['>', ns, ['-', cap, now]], cap, ['+', now, ns]]]
                        ],
                        [
                            while,
                            ['and', ['>=', now, 0], ['<', now, dl]],
                            [
                                'let*',
                                [
                                    [left, i64, ['-', dl, now]],
                                    [slice, i64, ['+', now, ['if', ['<', left, 10000000], left, 10000000]]],
                                    [rc, i64, [call, "rt_acr_reactor_wait_park", -1, 0, slice, 0, 0, 0]]
                                ],
                                ['if', ['==', rc, -4], ['call-void', "rt_acr_poll_slow"]],
                                ['if', ['<', rc, 0], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[sig, val, [call, "rt_acr_signal_take"]]],
                                ['if', ['!=', ['val->i64', sig], ['val->i64', [nil]]], [ret, sig]]
                            ],
                            ['set!', now, [call, "rt_acr_now_ns"]]
                        ],
                        [ret, [nil]]
                    ]
                ]
            ]
        ]
    ].

