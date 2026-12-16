% [Alien pure view (erlang) | 5 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_acr_reactor_tcp_read_routines/0, xa_acr_reactor_tcp_peer_routines/0]).

%% Return Alien-S v2 routines for the worker-local hazard-pinned TCP read fast path.
% local
xa_acr_reactor_tcp_pinned_routines() ->
    [[routine, "rt_acr_tcp_read_pinned", [['$x7', th, max_b, tmo_ms, pins]], '->', [val], [
        'if',
        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_inited"]], 0], 0],
        ['call-void', "rt_acr_reactor_ensure"]
    ], ['$x9', [
        tbl,
        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
        fdst,
        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0],
        deadline,
        -1,
        dlp,
        ['ptr->i64', [alloca, 8]],
        rel_used,
        0,
        checked_dtok,
        0
    ], ['if', ['==', tbl, 0], [ret, [nil]]], [
        '$x9',
        [tslot, ['+', tbl, [shl, ['and', th, 1048575], 6]], want_gen, [shr, th, 20]],
        [
            while,
            ['==', 1, 1],
            [
                '$x16',
                [
                    'and',
                    ['!=', checked_dtok, 0],
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_pins"]], 0], 0]
                ],
                "rt_acr_tcp_read_core",
                ['fix-word', [shl, th, 3]],
                ['fix-word', [shl, max_b, 3]],
                ['fix-word', [shl, tmo_ms, 3]],
                0
            ],
            [
                '$x8',
                [
                    cw,
                    [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0],
                    wid_p,
                    [load, i64, ['i64->ptr', cw], 72],
                    ps,
                    ['+', pins, [shl, wid_p, 6]]
                ],
                ['store-rel', i64, ['i64->ptr', ps], 0, th],
                [
                    '$x9',
                    [st, ['load-acq', i64, ['i64->ptr', tslot], 8]],
                    [
                        '$x11',
                        [
                            'or',
                            ['==', ['and', st, 2097151], 0],
                            ['!=', ['and', st, 2097152], 0],
                            ['!=', ['load-acq', i64, ['i64->ptr', tslot], 0], want_gen]
                        ],
                        ['store-rel', i64, ['i64->ptr', ps], 0, 0],
                        [ret, [nil]]
                    ],
                    [
                        '$x11',
                        ['or', ['==', ['and', st, 4194304], 0], ['!=', ['$x21', st, 54, 511], ['+', wid_p, 1]]],
                        ['store-rel', i64, ['i64->ptr', ps], 0, 0],
                        [
                            '$x9',
                            [rem_ms, tmo_ms],
                            [
                                'if',
                                ['>', deadline, 0],
                                [
                                    '$x9',
                                    [left, ['-', deadline, [call, "rt_acr_now_ns"]]],
                                    ['if', ['<=', left, 0], [ret, [nil]]],
                                    ['set!', rem_ms, [sdiv, ['+', left, 999999], 1000000]]
                                ]
                            ],
                            [
                                tailcall,
                                "rt_acr_tcp_read_core",
                                ['fix-word', [shl, th, 3]],
                                ['fix-word', [shl, max_b, 3]],
                                ['fix-word', [shl, rem_ms, 3]],
                                0
                            ]
                        ]
                    ],
                    [
                        '$x8',
                        [
                            fd,
                            ['-', ['and', st, 2097151], 1],
                            epp,
                            ['if', ['and', ['!=', fdst, 0], ['u<', fd, 1048576]], ['$x40', fdst, 4, [shl, fd, 6]], 0],
                            e0,
                            ['if', ['==', epp, 0], 0, [zext, i64, ['load-acq', i32, ['i64->ptr', epp], 0]]],
                            wtok,
                            0
                        ],
                        [
                            '$x13',
                            checked_dtok,
                            [
                                '$x9',
                                [dtok, ['$x6', tslot, 16]],
                                ['set!', checked_dtok, 1],
                                [
                                    '$x12',
                                    dtok,
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', tslot], 16, 0],
                                        ['$x15', ['and', ['!=', epp, 0], ['!=', tmo_ms, 0], ['==', e0, ['-', dtok, 1]]], wtok, dtok]
                                    ]
                                ]
                            ]
                        ],
                        [
                            '$x13',
                            wtok,
                            [
                                '$x8',
                                [
                                    rb_pages,
                                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_rbufs"]], 0],
                                    buf,
                                    [
                                        '$x12',
                                        rb_pages,
                                        ['+', rb_pages, [shl, ['+', wid_p, [shl, wid_p, 1]], 16]],
                                        [call, "rt_acr_tcp_rbuf"]
                                    ],
                                    rc,
                                    -4
                                ],
                                ['$x11', ['==', buf, 0], ['store-rel', i64, ['i64->ptr', ps], 0, 0], [ret, [nil]]],
                                [while, ['==', rc, -4], ['set!', rc, [sys, recvfrom, fd, buf, max_b, 64, 0, 0]]],
                                [
                                    '$x11',
                                    ['!=', rc, -11],
                                    [
                                        'if',
                                        ['and', ['>', rc, 0], ['<', rc, max_b], ['!=', epp, 0], ['<', e0, 2147483648]],
                                        [store, i64, ['i64->ptr', tslot], 16, ['+', e0, 1]]
                                    ],
                                    [
                                        'if',
                                        ['and', ['==', rc, 0], ['!=', ['and', ['load-acq', i64, ['i64->ptr', tslot], 8], 2097152], 0]],
                                        ['set!', rc, -1]
                                    ],
                                    ['store-rel', i64, ['i64->ptr', ps], 0, 0],
                                    ['$x14', ['<=', rc, 0], ['if', ['==', rc, 0], [data, "acr_d_reactor_empty"], [nil]]],
                                    [ret, [call, "rt_w1s_str_from_buf", buf, rc]]
                                ]
                            ]
                        ],
                        ['$x11', ['==', tmo_ms, 0], ['store-rel', i64, ['i64->ptr', ps], 0, 0], [ret, [nil]]],
                        [
                            '$x9',
                            [wdl, -1, relp, 0],
                            [
                                'if',
                                ['>', tmo_ms, 0],
                                [
                                    '$x13',
                                    rel_used,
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
                            [
                                '$x11',
                                ['and', ['>', tmo_ms, 0], ['==', relp, 0], ['<', wdl, 0]],
                                ['store-rel', i64, ['i64->ptr', ps], 0, 0],
                                [ret, [nil]]
                            ],
                            [
                                '$x8',
                                [
                                    pdl,
                                    ['$x12', relp, ['-', 0, relp], ['if', ['<', wdl, 0], 0, wdl]],
                                    wr,
                                    [
                                        'if',
                                        ['and', ['!=', relp, 0], ['>=', tmo_ms, 50], ['u<', fd, 1048576]],
                                        [call, "rt_acr_reactor_wait_park_fast", fd, th, tslot, relp, cw, wtok],
                                        [call, "rt_acr_reactor_wait_park", fd, 1, pdl, ['+', th, 1], 0, ['$x20', 1, wtok, 1]]
                                    ]
                                ],
                                ['$x12', relp, ['$x9', [d, ['$x6', dlp, 0]], ['$x15', ['>', d, 0], deadline, d]]],
                                ['if', ['<=', wr, 0], [ret, [nil]]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]]]].

%% Return Alien-S v2 routines for the worker-local hazard-pinned io_uring pbuf read fast path.
% local
xa_acr_reactor_tcp_upb_pinned_routines() ->
    [[routine, "rt_acr_upb_read_pinned", [[th, i64], [max_b, i64], [tmo_ms, i64], [pins, i64]], '->', [val], ['let*', [[tbl, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0]], [fdst, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_fdst"]], 0]], [shs, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_reactor_wshards"]], 0]], [cw, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0]]], ['if', ['or', ['==', tbl, 0], ['==', fdst, 0], ['==', shs, 0], ['==', cw, 0]], [ret, ['fix-word', 0]]], ['let*', [[wid, i64, [load, i64, ['i64->ptr', cw], 72]], [want, i64, ['+', wid, 1]], [tslot, i64, ['+', tbl, [shl, ['and', th, 1048575], 6]]], [want_gen, i64, [shr, th, 20]], [ps, i64, ['+', pins, [shl, wid, 6]]], [lbuf, i64, ['ptr->i64', [alloca, 4096]]], [w, i64, ['ptr->i64', [alloca, 208]]]], ['store-rel', i64, ['i64->ptr', ps], 0, th], ['let*', [[st, i64, ['load-acq', i64, ['i64->ptr', tslot], 8]], [fd, i64, ['-', ['and', st, 2097151], 1]]], ['if', ['or', ['<', fd, 0], ['!=', ['and', st, 2097152], 0], ['!=', ['load-acq', i64, ['i64->ptr', tslot], 0], want_gen]], [progn, ['store-rel', i64, ['i64->ptr', ps], 0, 0], [ret, [nil]]]], ['if', ['or', ['==', ['and', st, 4194304], 0], ['!=', ['and', [shr, st, 54], 511], want], ['u>=', fd, 65536], ['!=', ['load-acq', i64, ['i64->ptr', tslot], 32], 0], ['!=', ['load-acq', i64, ['i64->ptr', ['+', fdst, [shl, fd, 6]]], 16], want]], [progn, ['store-rel', i64, ['i64->ptr', ps], 0, 0], [ret, ['fix-word', 0]]]], ['let', [[sb, i64, ['+', shs, [shl, wid, 7]]], [sp, i64, ['+', fdst, [shl, fd, 6]]], [act, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122888]], 0]], [wk, i64, 0]], ['if', ['==', act, 0], [progn, ['store-rel', i64, ['i64->ptr', ps], 0, 0], [ret, ['fix-word', 0]]]], ['if', ['!=', [xchg, i64, ['i64->ptr', sb], 0, 1], 0], ['call-void', "rt_spin_lock", sb]], ['let', [[r, i64, [load, i64, ['i64->ptr', sb], 48]]], ['if', ['or', ['!=', ['load-acq', i64, ['i64->ptr', sp], 16], want], ['==', r, 0], ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0], ['<=', [load, i64, ['i64->ptr', r], 376], 0], ['==', [load, i64, ['i64->ptr', r], 4064], 0]], [progn, ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['store-rel', i64, ['i64->ptr', ps], 0, 0], [ret, ['fix-word', 0]]]], ['let', [[e, i64, [call, "rt_acr_upb_ent", r, fd]]], ['if', ['==', [load, i64, ['i64->ptr', e], 0], 0], [progn, ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['store-rel', i64, ['i64->ptr', ps], 0, 0], [ret, ['fix-word', 0]]]], ['if', ['or', ['==', ['load-acq', i64, ['i64->ptr', act], 192], 2], ['!=', ['and', ['load-acq', i64, ['i64->ptr', tslot], 8], 2097152], 0], ['!=', ['load-acq', i64, ['i64->ptr', tslot], 0], want_gen]], [progn, ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['store-rel', i64, ['i64->ptr', ps], 0, 0], [ret, [nil]]]], [store, i64, ['i64->ptr', tslot], 16, 0], ['if', ['and', ['==', [load, i32, ['i64->ptr', e], 8], [trunc, i32, 0]], ['==', [load, i64, ['i64->ptr', e], 24], 0]], ['let', [[q_empty, i64, ['if', ['and', ['==', ['load-acq', i64, ['i64->ptr', cw], 8], 0], ['==', ['load-acq', i64, ['i64->ptr', cw], 80], 0]], 1, 0]], [pend, i64, [call, "rt_acr_uring_pending", r]]], ['if', ['!=', pend, 0], ['call-void', "rt_acr_uring_submit_wait", r, pend, 0], ['if', ['and', ['!=', q_empty, 0], ['==', [call, "rt_acr_uring_cq_ready", r], 0], ['!=', [call, "rt_acr_uring_needs_enter", r], 0]], ['call-void', "rt_acr_uring_wait", r, 0]]], ['if', ['and', ['!=', [call, "rt_acr_uring_cq_ready", r], 0], ['==', ['load-acq', i64, ['i64->ptr', r], 216], 0], ['or', ['!=', q_empty, 0], ['>=', ['and', ['-', [zext, i64, ['load-acq', i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 104]], 0]], [zext, i64, [load, i32, ['i64->ptr', [load, i64, ['i64->ptr', r], 96]], 0]]], 4294967295], 16]]], ['set!', wk, [call, "rt_acr_uring_harvest_locked", sb, r, 0]]]]], ['let', [[got, i64, [call, "rt_acr_upb_take_locked", r, e, lbuf, max_b]]], ['if', ['>', got, 0], [progn, ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['store-rel', i64, ['i64->ptr', ps], 0, 0], ['if', ['!=', wk, 0], [call, "rt_acr_wake_batch_on_worker", cw, wk, 0]], [ret, [call, "rt_w1s_str_from_buf", lbuf, got]]]]], ['let', [['end', i64, [load, i64, ['i64->ptr', e], 24]]], ['if', ['!=', 'end', 0], ['let', [[cl, i64, ['and', ['load-acq', i64, ['i64->ptr', tslot], 8], 2097152]]], [store, i64, ['i64->ptr', e], 24, 0], ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['store-rel', i64, ['i64->ptr', ps], 0, 0], ['if', ['!=', wk, 0], [call, "rt_acr_wake_batch_on_worker", cw, wk, 0]], [ret, ['if', ['and', ['==', 'end', 1], ['==', cl, 0]], [data, "acr_d_reactor_empty"], [nil]]]]]], ['if', ['or', ['==', [load, i64, ['i64->ptr', e], 0], 0], ['!=', ['load-acq', i64, ['i64->ptr', r], 216], 0]], [progn, ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['store-rel', i64, ['i64->ptr', ps], 0, 0], ['if', ['!=', wk, 0], [call, "rt_acr_wake_batch_on_worker", cw, wk, 0]], [ret, ['fix-word', 0]]]], ['let', [[wp, ptr, ['i64->ptr', w]], [rel, i64, ['if', ['>', tmo_ms, 0], ['*', ['if', ['>', tmo_ms, 86400000], 86400000, tmo_ms], 1000000], 0]], [old_hd, i64, [load, i64, ['i64->ptr', sb], 24]], [fh, i64, [load, i64, ['i64->ptr', sp], 8]]], [store, i64, wp, 0, old_hd], [store, i64, wp, 8, 0], [store, i64, wp, 16, fd], [store, i64, wp, 24, 1], [store, i64, wp, 32, 0], [store, i64, wp, 40, act], [store, i64, wp, 48, 0], [store, i64, wp, 56, 0], [store, i64, wp, 64, ['+', th, 1]], [store, i64, wp, 72, 0], [store, i64, wp, 80, 0], [store, i64, wp, 88, 0], [store, i64, wp, 104, 0], [store, i64, wp, 112, 4], [store, i64, wp, 120, fh], [store, i64, wp, 128, 0], [store, i64, wp, 144, rel], [store, i64, wp, 152, 27], [store, i64, wp, 160, 0], [store, i64, wp, 168, 0], [store, i64, wp, 176, 0], [store, i64, wp, 184, lbuf], [store, i64, wp, 192, max_b], ['store-rel', i64, ['i64->ptr', act], 216, 0], ['if', ['!=', old_hd, 0], [store, i64, ['i64->ptr', old_hd], 8, w]], [store, i64, ['i64->ptr', sb], 24, w], ['if', ['!=', fh, 0], [store, i64, ['i64->ptr', fh], 128, w]], [store, i64, ['i64->ptr', sp], 8, w], ['store-rel', i64, ['i64->ptr', sb], 32, ['+', [load, i64, ['i64->ptr', sb], 32], 1]], ['if', ['!=', rel, 0], ['let', [[sbf, i64, [load, i64, ['i64->ptr', sb], 80]]], ['if', ['==', ['and', sbf, 2], 0], ['let', [[stc, i64, [load, i64, ['i64->ptr', cw], 48]]], ['if', ['==', [load, i64, ['i64->ptr', ['+', stc, 127512]], 0], 0], ['let', [[ln, i64, [load, i64, ['i64->ptr', ['+', stc, 126464]], 0]]], [store, i64, ['i64->ptr', ['+', stc, 127512]], 0, ['if', ['>', ln, 0], ln, 1]]]], ['store-rel', i64, ['i64->ptr', sb], 80, ['or', sbf, 2]]]]]], ['store-rel', i64, ['i64->ptr', sb], 0, 0], ['store-rel', i64, ['i64->ptr', ps], 0, 0], ['if', ['!=', wk, 0], [call, "rt_acr_wake_batch_on_worker", cw, wk, 0]], xa_acr_links_io_fast_handoff_form(63), [while, ['==', ['load-acq', i64, ['i64->ptr', w], 56], 0], ['call-void', "rt_acr_park_wait_io", act]], ['let', [[rc, i64, [load, i64, ['i64->ptr', w], 48]]], ['if', ['>', rc, 0], [ret, [call, "rt_w1s_str_from_buf", lbuf, rc]]], ['if', ['or', ['==', rc, -1000], ['==', rc, -105]], [ret, ['fix-word', 0]]], ['if', ['==', rc, -2000], ['let', [[st2, i64, ['load-acq', i64, ['i64->ptr', tslot], 8]]], ['if', ['and', ['!=', ['and', st2, 2097151], 0], ['==', ['and', st2, 2097152], 0], ['==', ['load-acq', i64, ['i64->ptr', tslot], 0], want_gen]], [ret, [data, "acr_d_reactor_empty"]]]]], [ret, [nil]]]]]]]]]]]].

%% Return Alien-S v2 routines for owned-handle TCP reads: the worker scratch-region lookup, the stack-buffer entry for
%% threads with no ACR worker, and the shared receive loop.
% local
xa_acr_reactor_tcp_read_core_routines() ->
    [[
        routine,
        "rt_acr_tcp_rbuf",
        nil,
        i64,
        [
            '$x8',
            [
                slot,
                ['sym-addr', "acr_tcp_rbufs"],
                pages,
                ['load-acq', i64, ['i64->ptr', slot], 0],
                cw,
                [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0],
                warr,
                ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_workers_ptr"]], 0]
            ],
            ['if', ['or', ['==', cw, 0], ['u<', cw, warr], ['u>=', ['-', cw, warr], 49152]], [ret, 0]],
            [
                '$x13',
                pages,
                [
                    '$x9',
                    [m, [sys, mmap, 0, 50200576, 3, 16418, -1, 0]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                    [impl, ['linux-kernel', [call, "rt_acr_madvise", m, 50200576, 15]], [portable, [progn]]],
                    [
                        'let-mv',
                        [[seen, i64], [ok, b1]],
                        [cas, i64, ['i64->ptr', slot], 0, 0, m],
                        ['if', ok, ['set!', pages, m], [progn, ['sys-void', munmap, m, 50200576], ['set!', pages, seen]]]
                    ]
                ]
            ],
            [ret, ['+', pages, [shl, [shr, ['-', cw, warr], 6], 16]]]
        ]
    ], [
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
    ], [routine, "rt_acr_tcp_read_core", [[fd_val, val], [max_bytes_val, val], [timeout_ms_val, val], [sbuf, i64]], '->', [val], ['call-void', "rt_w1s_chk_cap", 8], ['$x9', [fw, ['val->i64', fd_val], mw, ['val->i64', max_bytes_val], tw, ['val->i64', timeout_ms_val]], [
        'if',
        ['or', ['!=', ['and', fw, 7], 0], ['!=', ['and', mw, 7], 0], ['!=', ['and', tw, 7], 0]],
        [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
    ], [
        '$x9',
        [max_b, [sar, mw, 3], tmo_ms, [sar, tw, 3], th, [sar, fw, 3]],
        ['if', ['or', ['<', max_b, 0], ['>', max_b, 16777216]], [ret, [nil]]],
        [
            'if',
            [
                'and',
                ['==', sbuf, 0],
                ['>', max_b, 0],
                ['<=', max_b, 65536],
                ['>=', th, 1048576],
                ['u<', th, 1152921504606846976]
            ],
            [
                '$x9',
                [
                    pins,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_pins"]], 0],
                    tbl_p,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                    cw_p,
                    [load, i64, ['i64->ptr', ['+', ['tc-load', base], 122896]], 0],
                    upb_on,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_uring_pbuf_on"]], 0]
                ],
                [
                    'if',
                    ['and', ['!=', pins, 0], ['!=', tbl_p, 0], ['!=', cw_p, 0]],
                    [
                        '$x9',
                        [st0, ['load-acq', i64, ['i64->ptr', ['+', tbl_p, [shl, ['and', th, 1048575], 6]]], 8]],
                        [
                            'if',
                            [
                                'and',
                                ['!=', ['and', st0, 4194304], 0],
                                ['==', ['$x21', st0, 54, 511], ['+', ['$x6', cw_p, 72], 1]]
                            ],
                            [
                                '$x13',
                                upb_on,
                                [tailcall, "rt_acr_tcp_read_pinned", th, max_b, tmo_ms, pins],
                                [
                                    'if',
                                    ['and', ['<=', max_b, 4096], ['or', ['<', tmo_ms, 0], ['>=', tmo_ms, 50]]],
                                    [
                                        'let',
                                        [[ur, val, [call, "rt_acr_upb_read_pinned", th, max_b, tmo_ms, pins]]],
                                        ['$x12', ['val->i64', ur], [ret, ur]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            '$x9',
            [fd, [call, "rt_acr_tcp_fd_get", th]],
            ['if', ['<', fd, 0], [ret, [nil]]],
            [
                '$x13',
                max_b,
                [progn, ['call-void', "rt_acr_tcp_fd_put", th], [ret, [data, "acr_d_reactor_empty"]]]
            ],
            [
                'let',
                [[u, val, [call, "rt_acr_upb_read", th, fd, max_b, tmo_ms]]],
                ['$x12', ['val->i64', u], [ret, u]]
            ],
            [
                '$x8',
                [
                    buf,
                    0,
                    mcap,
                    0,
                    deadline,
                    -1,
                    rc,
                    -1,
                    tslot,
                    [
                        '+',
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "acr_tcp_fd_tbl"]], 0],
                        [shl, ['and', th, 1048575], 6]
                    ],
                    epp,
                    [call, "rt_acr_reactor_fdep_ptr", fd],
                    dtok,
                    ['if', ['==', [load, i64, ['i64->ptr', tslot], 24], 1], ['$x6', tslot, 16], 0],
                    wtok,
                    ['if', ['and', ['!=', dtok, 0], ['!=', epp, 0], ['!=', tmo_ms, 0]], dtok, 0],
                    dlp,
                    ['ptr->i64', [alloca, 8]],
                    rel_used,
                    0
                ],
                ['if', ['!=', dtok, 0], [store, i64, ['i64->ptr', tslot], 16, 0]],
                [
                    'if',
                    ['<=', max_b, ['if', ['==', sbuf, 0], 65536, 4096]],
                    ['set!', buf, sbuf],
                    [
                        '$x8',
                        [cap, ['and', ['+', max_b, 4095], -4096], m, [sys, mmap, 0, cap, 3, 34, -1, 0]],
                        [
                            '$x11',
                            ['or', ['<=', m, 0], ['u>', m, -4096]],
                            ['call-void', "rt_acr_tcp_fd_put", th],
                            [ret, [nil]]
                        ],
                        ['$x10', buf, m, mcap, cap]
                    ]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x11',
                        ['and', ['==', sbuf, 0], ['==', mcap, 0], ['==', wtok, 0]],
                        ['set!', buf, [call, "rt_acr_tcp_rbuf"]],
                        ['$x11', ['==', buf, 0], ['call-void', "rt_acr_tcp_fd_put", th], [ret, [nil]]]
                    ],
                    [
                        '$x9',
                        [e0, ['if', ['==', epp, 0], 0, [zext, i64, ['load-acq', i32, ['i64->ptr', epp], 0]]]],
                        [
                            '$x11',
                            ['and', ['!=', wtok, 0], ['!=', e0, ['-', wtok, 1]]],
                            ['set!', wtok, 0],
                            [
                                '$x11',
                                ['and', ['==', sbuf, 0], ['==', mcap, 0]],
                                ['set!', buf, [call, "rt_acr_tcp_rbuf"]],
                                ['$x11', ['==', buf, 0], ['call-void', "rt_acr_tcp_fd_put", th], [ret, [nil]]]
                            ]
                        ],
                        ['set!', rc, ['$x12', wtok, -11, [sys, recvfrom, fd, buf, max_b, 64, 0, 0]]],
                        ['if', ['==', rc, -4], [continue]],
                        [
                            '$x11',
                            ['!=', rc, -11],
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
                    ],
                    ['if', ['==', tmo_ms, 0], [break]],
                    [
                        '$x9',
                        [wdl, -1, tk, wtok, relp, 0],
                        ['set!', wtok, 0],
                        [
                            'if',
                            ['>', tmo_ms, 0],
                            [
                                '$x13',
                                rel_used,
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
                            '$x9',
                            [
                                wr,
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
                            ],
                            ['$x12', relp, ['$x9', [d, ['$x6', dlp, 0]], ['$x15', ['>', d, 0], deadline, d]]],
                            ['if', ['<=', wr, 0], [break]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['and', ['==', rc, 0], ['!=', ['and', ['load-acq', i64, ['i64->ptr', tslot], 8], 2097152], 0]],
                    ['set!', rc, -1]
                ],
                ['call-void', "rt_acr_tcp_fd_put", th],
                [
                    '$x11',
                    ['<=', rc, 0],
                    ['if', ['>', mcap, 0], ['sys-void', munmap, buf, mcap]],
                    [ret, ['if', ['==', rc, 0], [data, "acr_d_reactor_empty"], [nil]]]
                ],
                [
                    'let',
                    [[out, val, [call, "rt_w1s_str_from_buf", buf, rc]]],
                    ['if', ['>', mcap, 0], ['sys-void', munmap, buf, mcap]],
                    [ret, out]
                ]
            ]
        ]
    ]]]].

%% Assemble the worker scratch-region, pinned fast-path, stack-buffer, and general TCP read routines.
xa_acr_reactor_tcp_read_routines() ->
    xa_air_rt_w1n_expand_list(
        xa_acr_reactor_concat(
            [
                xa_acr_reactor_tcp_pinned_routines(),
                xa_acr_reactor_tcp_upb_pinned_routines(),
                xa_acr_reactor_tcp_read_core_routines()
            ]
        ),
        nil,
        xa_air_rt_w1n_stmpl(),
        nil
    ).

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
                            [ep, i64, ['+', tbl, [shl, ['and', th, 1048575], 6]]],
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

