% [Alien pure view (erlang) | 2 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_reactor_tcp_read_routines/0, xa_acr_reactor_tcp_peer_routines/0]).

%% Return Alien-S v2 routines for owned-handle TCP reads: the worker scratch-region lookup, the stack-buffer entry for
%% threads with no ACR worker, and the shared receive loop.
xa_acr_reactor_tcp_read_routines() ->
    [
        [
            routine,
            "rt_acr_tcp_rbuf",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [slot, i64, ['sym-addr', "acr_tcp_rbufs"]],
                    [pages, i64, ['load-acq', i64, ['i64->ptr', slot], 0]],
                    [cw, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]],
                    [warr, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]]
                ],
                ['if', ['or', ['==', cw, 0], ['u<', cw, warr], ['u>=', ['-', cw, warr], 12288]], [ret, 0]],
                [
                    'if',
                    ['==', pages, 0],
                    [
                        'let',
                        [[m, i64, [sys, mmap, 0, 12451840, 3, 16418, -1, 0]]],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                        [call, "rt_acr_madvise", m, 12451840, 15],
                        [
                            'let-mv',
                            [[seen, i64], [ok, b1]],
                            [cas, i64, ['i64->ptr', slot], 0, 0, m],
                            ['if', ok, ['set!', pages, m], [progn, ['sys-void', munmap, m, 12451840], ['set!', pages, seen]]]
                        ]
                    ]
                ],
                [ret, ['+', pages, [shl, [shr, ['-', cw, warr], 6], 16]]]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_read_stk",
            [[fd_val, val], [max_bytes_val, val], [timeout_ms_val, val]],
            '->',
            [val],
            [
                'let',
                [[sbuf, i64, ['ptr->i64', [alloca, 4096]]]],
                [ret, [call, "rt_acr_tcp_read_core", fd_val, max_bytes_val, timeout_ms_val, sbuf]]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_read_core",
            [[fd_val, val], [max_bytes_val, val], [timeout_ms_val, val], [sbuf, i64]],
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
                            'let',
                            [[u, val, [call, "rt_acr_upb_read", th, fd, max_b, tmo_ms]]],
                            ['if', ['!=', ['val->i64', u], 0], [ret, u]]
                        ],
                        [
                            'let*',
                            [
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
                                [
                                    dtok,
                                    i64,
                                    ['if', ['==', [load, i64, ['i64->ptr', tslot], 24], 1], [load, i64, ['i64->ptr', tslot], 16], 0]
                                ],
                                [wtok, i64, ['if', ['and', ['!=', dtok, 0], ['!=', epp, 0], ['!=', tmo_ms, 0]], dtok, 0]],
                                [dlp, i64, ['ptr->i64', [alloca, 8]]],
                                [rel_used, i64, 0]
                            ],
                            ['if', ['!=', dtok, 0], [store, i64, ['i64->ptr', tslot], 16, 0]],
                            [
                                'if',
                                ['<=', max_b, ['if', ['==', sbuf, 0], 65536, 4096]],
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
                                    'if',
                                    ['and', ['==', sbuf, 0], ['==', mcap, 0], ['==', wtok, 0]],
                                    [
                                        progn,
                                        ['set!', buf, [call, "rt_acr_tcp_rbuf"]],
                                        ['if', ['==', buf, 0], [progn, ['call-void', "rt_acr_tcp_fd_put", th], [ret, [nil]]]]
                                    ]
                                ],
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
        ]
    ].

%% Return Alien-S v2 routines for the owned-handle TCP peer address query.
xa_acr_reactor_tcp_peer_routines() ->
    [
        [
            routine,
            "rt_acr_tcp_peer_format",
            [[ip, val], [family, i64], [port, i64], [mapped, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [buf, i64, ['ptr->i64', [alloca, 64]]],
                    [p, ptr, ['i64->ptr', buf]],
                    [raw, i64, ['-', ['val->i64', ip], 2]],
                    [n, i64, [load, i64, ['i64->ptr', raw], 8]],
                    [pos, i64, 64],
                    ['rem', i64, port]
                ],
                [
                    while,
                    ['==', 1, 1],
                    ['set!', pos, ['-', pos, 1]],
                    [store, i8, p, pos, [trunc, i8, ['+', 48, [urem, 'rem', 10]]]],
                    ['set!', 'rem', [udiv, 'rem', 10]],
                    ['if', ['==', 'rem', 0], [break]]
                ],
                ['set!', pos, ['-', pos, 1]],
                [store, i8, p, pos, [trunc, i8, 58]],
                [
                    'if',
                    ['==', family, 10],
                    [progn, ['set!', pos, ['-', pos, 1]], [store, i8, p, pos, [trunc, i8, 93]]]
                ],
                ['set!', pos, ['-', pos, n]],
                [memcpy, ['i64->ptr', ['+', buf, pos]], ['i64->ptr', ['+', raw, 16]], n],
                [
                    'if',
                    ['!=', mapped, 0],
                    [
                        progn,
                        ['set!', pos, ['-', pos, 7]],
                        [
                            memcpy,
                            ['i64->ptr', ['+', buf, pos]],
                            ['i64->ptr', ['val->i64', [data, "acr_d_tcp_peer_mapped"]]],
                            7
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', family, 10],
                    [progn, ['set!', pos, ['-', pos, 1]], [store, i8, p, pos, [trunc, i8, 91]]]
                ],
                [ret, [call, "rt_w1s_str_from_buf", ['+', buf, pos], ['-', 64, pos]]]
            ]
        ],
        [
            routine,
            "rt_acr_tcp_peer_addr",
            [[fd_val, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                'let',
                [[fw, i64, ['val->i64', fd_val]]],
                ['if', ['!=', ['and', fw, 7], 0], [ret, [nil]]],
                [
                    'let*',
                    [[th, i64, [sar, fw, 3]], [fd, i64, [call, "rt_acr_tcp_fd_get", th]]],
                    ['if', ['<', fd, 0], [ret, [nil]]],
                    [
                        'let*',
                        [
                            [tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]],
                            [ep, i64, ['+', tbl, [shl, ['and', th, 4095], 6]]],
                            [kind, i64, ['if', ['==', tbl, 0], -1, [load, i64, ['i64->ptr', ep], 24]]]
                        ],
                        ['if', ['!=', kind, 1], [progn, ['call-void', "rt_acr_tcp_fd_put", th], [ret, [nil]]]],
                        [
                            'let',
                            [[sa_i, i64, ['ptr->i64', [alloca, 32]]], [alen_i, i64, ['ptr->i64', [alloca, 8]]], [rc, i64, -1]],
                            [memset, ['i64->ptr', sa_i], 0, 32],
                            [store, i32, ['i64->ptr', alen_i], 0, [trunc, i32, 32]],
                            [
                                impl,
                                [windows, ['set!', rc, [call, "rt_pal_getpeername", fd, sa_i, alen_i]]],
                                [apple, ['set!', rc, [call, "rt_acr_sys_getpeername", fd, sa_i, alen_i]]],
                                [portable, ['set!', rc, [call, "rt_acr_sys_getpeername", fd, sa_i, alen_i]]]
                            ],
                            ['call-void', "rt_acr_tcp_fd_put", th],
                            ['if', ['<', rc, 0], [ret, [nil]]],
                            [
                                'let*',
                                [
                                    [alen, i64, [zext, i64, [load, i32, ['i64->ptr', alen_i], 0]]],
                                    [fam, i64, [zext, i64, [load, i16, ['i64->ptr', sa_i], 0]]],
                                    [
                                        port,
                                        i64,
                                        [
                                            'or',
                                            [shl, [zext, i64, [load, i8, ['i64->ptr', sa_i], 2]], 8],
                                            [zext, i64, [load, i8, ['i64->ptr', sa_i], 3]]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['and', ['==', fam, 2], ['>=', alen, 16]],
                                    [tailcall, "rt_acr_tcp_peer_format", [call, "rt_acr_fmt_ipv4", ['+', sa_i, 4]], fam, port, 0]
                                ],
                                [
                                    'if',
                                    ['and', ['==', fam, 10], ['>=', alen, 28]],
                                    [
                                        'let',
                                        [[addr, ptr, ['i64->ptr', ['+', sa_i, 8]]]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', [load, i64, addr, 0], 0],
                                                ['==', [load, i16, addr, 8], [trunc, i16, 0]],
                                                ['==', [load, i16, addr, 10], [trunc, i16, 65535]]
                                            ],
                                            [tailcall, "rt_acr_tcp_peer_format", [call, "rt_acr_fmt_ipv4", ['+', sa_i, 20]], fam, port, 1],
                                            [tailcall, "rt_acr_tcp_peer_format", [call, "rt_acr_fmt_ipv6", ['+', sa_i, 8]], fam, port, 0]
                                        ]
                                    ]
                                ],
                                [ret, [nil]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

