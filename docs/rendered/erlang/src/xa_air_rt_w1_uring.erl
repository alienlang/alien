% [Alien pure view (erlang) | 23 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1u_data/0, xa_air_rt_w1u_lock_routine/0, xa_air_rt_w1u_unlock_routine/0, xa_air_rt_w1u_slot_addr_routine/0, xa_air_rt_w1u_fd_mmap_ro_routine/0, xa_air_rt_w1u_handle_decode_routine/0, xa_air_rt_w1u_fd_munmap_routine/0, xa_air_rt_w1u_fd_mmap_len_routine/0, xa_air_rt_w1u_check_range_routine/0, xa_air_rt_w1u_acquire_reader_routine/0, xa_air_rt_w1u_release_reader_routine/0, xa_air_rt_w1u_fd_mmap_read_u8_routine/0, xa_air_rt_w1u_fd_mmap_read_i64_routine/0, xa_air_rt_w1u_fd_mmap_read_i64_vec_routine/0, xa_air_rt_w1u_fd_mmap_read_f64_vec_routine/0, xa_air_rt_w1u_uring_probe_routine/0, xa_air_rt_w1u_pwrite_fallback_routine/0, xa_air_rt_w1u_pread_fallback_routine/0, xa_air_rt_w1u_uring_submit_routine/0, xa_air_rt_w1u_check_vec_routine/0, xa_air_rt_w1u_uring_batch_pwrite_routine/0, xa_air_rt_w1u_uring_batch_pread_u8_routine/0, xa_air_rt_w1u_routines/0]).

%% Returns static data forms for uring/mmap error strings.
%% The 8208-byte (16B-aligned for .bss) spinlock-protected slot table (rt_mmap_tab) is emitted in xa_comp_mod/xa_be_a64_prog_a.
xa_air_rt_w1u_data() ->
    [
        [data, "rt_d_w1u_bad_vec", "string", "uring: expected vec"],
        [data, "rt_d_w1u_bad_strv", "string", "uring: expected vec of strings"],
        [data, "rt_d_w1u_max_batch", "string", "uring: batch exceeds 1024 entries"]
    ].

%% Acquire the mmap slot-table spinlock (matches rt_w1s_ux_lock pattern).
xa_air_rt_w1u_lock_routine() ->
    [
        routine,
        "rt_w1u_lock",
        nil,
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[lp, ptr, ['i64->ptr', ['sym-addr', "rt_mmap_tab"]]]],
            [
                while,
                ['==', 1, 1],
                ['let-mv', [[old, i64], [ok, b1]], [cas, i64, lp, 0, 0, 1], ['if', ok, [break]]],
                ['spin-hint']
            ]
        ]
    ].

%% Release the mmap slot-table spinlock.
xa_air_rt_w1u_unlock_routine() ->
    [
        routine,
        "rt_w1u_unlock",
        nil,
        '->',
        nil,
        [attrs, noguard],
        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_mmap_tab"]], 0, 0]
    ].

%% Slot base address: rt_mmap_tab + 8 + slot_idx * 32.
xa_air_rt_w1u_slot_addr_routine() ->
    [
        routine,
        "rt_w1u_slot_addr",
        [[idx, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [ret, ['+', ['+', ['sym-addr', "rt_mmap_tab"], 8], [shl, idx, 5]]]
    ].

%% fd-mmap-ro: fstat-guarded read-only mmap into opaque handle (gen<<8|slot_idx).
xa_air_rt_w1u_fd_mmap_ro_routine() ->
    [
        routine,
        "rt_b_fd_mmap_ro",
        [[fd_v, val], [len_v, val], [off_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 2],
        [
            'if',
            [
                'or',
                ['!=', ['and', ['val->i64', fd_v], 7], 0],
                ['!=', ['and', ['val->i64', len_v], 7], 0],
                ['!=', ['and', ['val->i64', off_v], 7], 0]
            ],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [fd, i64, [sar, ['val->i64', fd_v], 3]],
                [mlen, i64, [sar, ['val->i64', len_v], 3]],
                [moff, i64, [sar, ['val->i64', off_v], 3]]
            ],
            ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
            [
                'if',
                ['or', ['<=', mlen, 0], ['<', moff, 0], ['!=', ['and', moff, 4095], 0]],
                [ret, ['fix-word', [shl, -22, 3]]]
            ],
            [
                'let',
                [[st, ptr, [alloca, 48]]],
                [
                    'let',
                    [[src, i64, [call, "rt_w1s_stat_fd", fd, st]]],
                    ['if', ['!=', src, 0], [ret, ['fix-word', [shl, -22, 3]]]],
                    [
                        'let*',
                        [[st_mode, i64, [load, i64, st, 0]], [st_size, i64, [load, i64, st, 8]]],
                        [
                            'if',
                            [
                                'or',
                                ['!=', ['and', st_mode, 61440], 32768],
                                ['<=', st_size, 0],
                                ['u>', moff, st_size],
                                ['u>', mlen, ['-', st_size, moff]]
                            ],
                            [ret, ['fix-word', [shl, -22, 3]]]
                        ],
                        ['call-void', "rt_w1u_lock"],
                        [
                            'let*',
                            [[slot_idx, i64, -1], [si, i64, 0]],
                            [
                                while,
                                ['<', si, 256],
                                [
                                    'let',
                                    [[sa, i64, [call, "rt_w1u_slot_addr", si]]],
                                    ['if', ['==', [load, i64, ['i64->ptr', sa], 0], 0], [progn, ['set!', slot_idx, si], [break]]]
                                ],
                                ['set!', si, ['+', si, 1]]
                            ],
                            [
                                'if',
                                ['<', slot_idx, 0],
                                [progn, ['call-void', "rt_w1u_unlock"], [ret, ['fix-word', [shl, -24, 3]]]]
                            ],
                            [
                                'let',
                                [[sa, i64, [call, "rt_w1u_slot_addr", slot_idx]]],
                                [store, i64, ['i64->ptr', sa], 0, 1],
                                [
                                    'let',
                                    [[gen, i64, [load, i64, ['i64->ptr', sa], 16]]],
                                    ['if', ['<', gen, 1], [store, i64, ['i64->ptr', sa], 16, 1]],
                                    [
                                        'let',
                                        [[gen2, i64, ['if', ['<', gen, 1], 1, gen]]],
                                        [store, i64, ['i64->ptr', sa], 24, 0],
                                        ['call-void', "rt_w1u_unlock"],
                                        [
                                            'let',
                                            [[addr, i64, [sys, mmap, 0, mlen, 1, 2, fd, moff]]],
                                            [
                                                'if',
                                                ['<', addr, 0],
                                                [
                                                    progn,
                                                    ['call-void', "rt_w1u_lock"],
                                                    ['let', [[sa2, i64, [call, "rt_w1u_slot_addr", slot_idx]]], [store, i64, ['i64->ptr', sa2], 0, 0]],
                                                    ['call-void', "rt_w1u_unlock"],
                                                    [ret, ['fix-word', [shl, addr, 3]]]
                                                ],
                                                [
                                                    progn,
                                                    ['sys-void', madvise, addr, mlen, 3],
                                                    ['call-void', "rt_w1u_lock"],
                                                    [
                                                        'let',
                                                        [[sa3, i64, [call, "rt_w1u_slot_addr", slot_idx]]],
                                                        [store, i64, ['i64->ptr', sa3], 0, addr],
                                                        [store, i64, ['i64->ptr', sa3], 8, mlen]
                                                    ],
                                                    ['call-void', "rt_w1u_unlock"],
                                                    [ret, ['fix-word', [shl, ['or', [shl, gen2, 8], slot_idx], 3]]]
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
        ]
    ].

%% Decode and validate opaque mmap handle under lock. Returns base addr (0 if unmapped/reserved/stale).
xa_air_rt_w1u_handle_decode_routine() ->
    [
        routine,
        "rt_w1u_handle_decode",
        [[handle, i64], [out, ptr]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [[slot_idx, i64, ['and', handle, 255]], [handle_gen, i64, [shr, handle, 8]]],
            ['if', ['u>=', slot_idx, 256], [ret, 0]],
            [
                'let',
                [[sa, i64, [call, "rt_w1u_slot_addr", slot_idx]]],
                [
                    'let*',
                    [
                        [base, i64, [load, i64, ['i64->ptr', sa], 0]],
                        [mlen, i64, [load, i64, ['i64->ptr', sa], 8]],
                        [gen, i64, [load, i64, ['i64->ptr', sa], 16]]
                    ],
                    ['if', ['or', ['u<=', base, 1], ['!=', gen, handle_gen]], [ret, 0]],
                    [store, i64, out, 0, mlen],
                    [ret, base]
                ]
            ]
        ]
    ].

%% fd-munmap: validate handle, require active_readers == 0, clear slot, bump gen, munmap.
xa_air_rt_w1u_fd_munmap_routine() ->
    [
        routine,
        "rt_b_fd_munmap",
        [[handle_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 2],
        ['if', ['!=', ['and', ['val->i64', handle_v], 7], 0], [ret, ['fix-word', [shl, -22, 3]]]],
        [
            'let',
            [[handle, i64, [sar, ['val->i64', handle_v], 3]]],
            ['if', ['<=', handle, 0], [ret, ['fix-word', [shl, -22, 3]]]],
            ['call-void', "rt_w1u_lock"],
            [
                'let',
                [[info, ptr, [alloca, 8]]],
                [
                    'let',
                    [[base, i64, [call, "rt_w1u_handle_decode", handle, info]]],
                    ['if', ['==', base, 0], [progn, ['call-void', "rt_w1u_unlock"], [ret, ['fix-word', [shl, -22, 3]]]]],
                    [
                        'let*',
                        [
                            [slot_idx, i64, ['and', handle, 255]],
                            [sa, i64, [call, "rt_w1u_slot_addr", slot_idx]],
                            [readers, i64, [load, i64, ['i64->ptr', sa], 24]]
                        ],
                        [
                            'if',
                            ['!=', readers, 0],
                            [progn, ['call-void', "rt_w1u_unlock"], [ret, ['fix-word', [shl, -16, 3]]]]
                        ],
                        [
                            'let*',
                            [[mlen, i64, [load, i64, info, 0]], [old_gen, i64, [load, i64, ['i64->ptr', sa], 16]]],
                            [store, i64, ['i64->ptr', sa], 0, 0],
                            [store, i64, ['i64->ptr', sa], 8, 0],
                            [store, i64, ['i64->ptr', sa], 16, ['+', old_gen, 1]],
                            [store, i64, ['i64->ptr', sa], 24, 0],
                            ['call-void', "rt_w1u_unlock"],
                            ['let', [[rc, i64, [sys, munmap, base, mlen]]], [ret, ['fix-word', [shl, rc, 3]]]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% fd-mmap-len: returns mapped byte length of handle or -EINVAL.
xa_air_rt_w1u_fd_mmap_len_routine() ->
    [
        routine,
        "rt_b_fd_mmap_len",
        [[handle_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 2],
        ['if', ['!=', ['and', ['val->i64', handle_v], 7], 0], [ret, ['fix-word', [shl, -22, 3]]]],
        [
            'let',
            [[handle, i64, [sar, ['val->i64', handle_v], 3]]],
            ['if', ['<=', handle, 0], [ret, ['fix-word', [shl, -22, 3]]]],
            ['call-void', "rt_w1u_lock"],
            [
                'let',
                [[info, ptr, [alloca, 8]]],
                [
                    'let',
                    [[base, i64, [call, "rt_w1u_handle_decode", handle, info]]],
                    ['if', ['==', base, 0], [progn, ['call-void', "rt_w1u_unlock"], [ret, ['fix-word', [shl, -22, 3]]]]],
                    [
                        'let',
                        [[mlen, i64, [load, i64, info, 0]]],
                        ['call-void', "rt_w1u_unlock"],
                        [ret, ['fix-word', [shl, mlen, 3]]]
                    ]
                ]
            ]
        ]
    ].

%% Internal: peek handle validity and bounds without holding active_readers (prevents leak across GC alloc).
xa_air_rt_w1u_check_range_routine() ->
    [
        routine,
        "rt_w1u_check_range",
        [[handle, i64], [off, i64], [nbytes, i64]],
        '->',
        [i64],
        [attrs, noguard],
        ['call-void', "rt_w1u_lock"],
        [
            'let',
            [[info, ptr, [alloca, 8]]],
            [
                'let',
                [[base, i64, [call, "rt_w1u_handle_decode", handle, info]]],
                ['if', ['==', base, 0], [progn, ['call-void', "rt_w1u_unlock"], [ret, 0]]],
                [
                    'let',
                    [[mlen, i64, [load, i64, info, 0]]],
                    ['call-void', "rt_w1u_unlock"],
                    [ret, ['if', ['or', ['u>', off, mlen], ['u>', nbytes, ['-', mlen, off]]], 0, 1]]
                ]
            ]
        ]
    ].

%% Internal: acquire reader refcount under lock, returning base (0 on failure). Writes mlen to out[0].
xa_air_rt_w1u_acquire_reader_routine() ->
    [
        routine,
        "rt_w1u_acquire_reader",
        [[handle, i64], [out, ptr]],
        '->',
        [i64],
        [attrs, noguard],
        ['call-void', "rt_w1u_lock"],
        [
            'let',
            [[base, i64, [call, "rt_w1u_handle_decode", handle, out]]],
            ['if', ['==', base, 0], [progn, ['call-void', "rt_w1u_unlock"], [ret, 0]]],
            [
                'let*',
                [
                    [slot_idx, i64, ['and', handle, 255]],
                    [sa, i64, [call, "rt_w1u_slot_addr", slot_idx]],
                    [readers, i64, [load, i64, ['i64->ptr', sa], 24]]
                ],
                [store, i64, ['i64->ptr', sa], 24, ['+', readers, 1]],
                ['call-void', "rt_w1u_unlock"],
                [ret, base]
            ]
        ]
    ].

%% Internal: release reader refcount under lock.
xa_air_rt_w1u_release_reader_routine() ->
    [
        routine,
        "rt_w1u_release_reader",
        [[handle, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let*',
            [[slot_idx, i64, ['and', handle, 255]], [sa, i64, [call, "rt_w1u_slot_addr", slot_idx]]],
            ['call-void', "rt_w1u_lock"],
            [
                'let',
                [[readers, i64, [load, i64, ['i64->ptr', sa], 24]]],
                [store, i64, ['i64->ptr', sa], 24, ['-', readers, 1]]
            ],
            ['call-void', "rt_w1u_unlock"]
        ]
    ].

%% fd-mmap-read-u8: bounds-checked copy from mapped region into fresh u8-vec (allocates before acquiring reader).
xa_air_rt_w1u_fd_mmap_read_u8_routine() ->
    [
        routine,
        "rt_b_fd_mmap_read_u8",
        [[handle_v, val], [off_v, val], [rlen_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 2],
        [
            'if',
            [
                'or',
                ['!=', ['and', ['val->i64', handle_v], 7], 0],
                ['!=', ['and', ['val->i64', off_v], 7], 0],
                ['!=', ['and', ['val->i64', rlen_v], 7], 0]
            ],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [handle, i64, [sar, ['val->i64', handle_v], 3]],
                [off, i64, [sar, ['val->i64', off_v], 3]],
                [rlen, i64, [sar, ['val->i64', rlen_v], 3]]
            ],
            [
                'if',
                ['or', ['<=', handle, 0], ['<', off, 0], ['<', rlen, 0], ['u>', rlen, 67108864]],
                [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
            ],
            [
                'if',
                ['==', [call, "rt_w1u_check_range", handle, off, rlen], 0],
                [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
            ],
            [
                'let',
                [[u8v, val, [call, "rt_b_u8_vec_make", ['fix-word', [shl, rlen, 3]], ['fix-word', 0]]]],
                ['if', ['==', rlen, 0], [ret, u8v]],
                [
                    'let',
                    [[info, ptr, [alloca, 8]]],
                    [
                        'let',
                        [[base, i64, [call, "rt_w1u_acquire_reader", handle, info]]],
                        ['if', ['==', base, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                        [
                            'let',
                            [[mlen, i64, [load, i64, info, 0]]],
                            [
                                'if',
                                ['or', ['u>', off, mlen], ['u>', rlen, ['-', mlen, off]]],
                                [
                                    progn,
                                    ['call-void', "rt_w1u_release_reader", handle],
                                    ['call-void', "rt_w1s_io_err"],
                                    [ret, [nil]]
                                ]
                            ],
                            [
                                'let',
                                [[dst, i64, ['+', ['-', ['val->i64', u8v], 5], 16]]],
                                [memcpy, ['i64->ptr', dst], ['i64->ptr', ['+', base, off]], rlen],
                                [store, i64, ['i64->ptr', ['-', ['val->i64', u8v], 5]], 8, rlen],
                                ['call-void', "rt_w1u_release_reader", handle],
                                [ret, u8v]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% fd-mmap-read-i64: bounds-checked 8-byte LE i64 load returning full 64-bit value via rt_i64_to_val.
xa_air_rt_w1u_fd_mmap_read_i64_routine() ->
    [
        routine,
        "rt_b_fd_mmap_read_i64",
        [[handle_v, val], [boff_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 2],
        [
            'if',
            ['or', ['!=', ['and', ['val->i64', handle_v], 7], 0], ['!=', ['and', ['val->i64', boff_v], 7], 0]],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [[handle, i64, [sar, ['val->i64', handle_v], 3]], [boff, i64, [sar, ['val->i64', boff_v], 3]]],
            [
                'if',
                ['or', ['<=', handle, 0], ['<', boff, 0]],
                [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
            ],
            [
                'let',
                [[info, ptr, [alloca, 8]]],
                [
                    'let',
                    [[base, i64, [call, "rt_w1u_acquire_reader", handle, info]]],
                    ['if', ['==', base, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [
                        'let',
                        [[mlen, i64, [load, i64, info, 0]]],
                        [
                            'if',
                            ['or', ['u>', boff, mlen], ['u>', 8, ['-', mlen, boff]]],
                            [
                                progn,
                                ['call-void', "rt_w1u_release_reader", handle],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'let',
                            [[v, i64, [load, i64, ['i64->ptr', ['+', base, boff]], 0]]],
                            ['call-void', "rt_w1u_release_reader", handle],
                            [ret, [call, "rt_i64_to_val", v]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% fd-mmap-read-i64-vec: bulk copy count i64s from mapped region into fresh i64-vec.
xa_air_rt_w1u_fd_mmap_read_i64_vec_routine() ->
    [
        routine,
        "rt_b_fd_mmap_read_i64_vec",
        [[handle_v, val], [boff_v, val], [count_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 2],
        [
            'if',
            [
                'or',
                ['!=', ['and', ['val->i64', handle_v], 7], 0],
                ['!=', ['and', ['val->i64', boff_v], 7], 0],
                ['!=', ['and', ['val->i64', count_v], 7], 0]
            ],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [handle, i64, [sar, ['val->i64', handle_v], 3]],
                [boff, i64, [sar, ['val->i64', boff_v], 3]],
                [count, i64, [sar, ['val->i64', count_v], 3]]
            ],
            [
                'if',
                ['or', ['<=', handle, 0], ['<', boff, 0], ['<', count, 0], ['u>', count, 8388608]],
                [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
            ],
            [
                'let',
                [[nbytes, i64, [shl, count, 3]]],
                [
                    'if',
                    ['==', [call, "rt_w1u_check_range", handle, boff, nbytes], 0],
                    [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[iv, val, [call, "rt_b_i64_vec_make", ['fix-word', [shl, count, 3]], ['fix-word', 0]]]],
                    ['if', ['==', nbytes, 0], [ret, iv]],
                    [
                        'let',
                        [[info, ptr, [alloca, 8]]],
                        [
                            'let',
                            [[base, i64, [call, "rt_w1u_acquire_reader", handle, info]]],
                            ['if', ['==', base, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                            [
                                'let',
                                [[mlen, i64, [load, i64, info, 0]]],
                                [
                                    'if',
                                    ['or', ['u>', boff, mlen], ['u>', nbytes, ['-', mlen, boff]]],
                                    [
                                        progn,
                                        ['call-void', "rt_w1u_release_reader", handle],
                                        ['call-void', "rt_w1s_io_err"],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    memcpy,
                                    ['i64->ptr', ['+', ['-', ['val->i64', iv], 5], 16]],
                                    ['i64->ptr', ['+', base, boff]],
                                    nbytes
                                ],
                                ['call-void', "rt_w1u_release_reader", handle],
                                [ret, iv]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% fd-mmap-read-f64-vec: bulk copy count IEEE-754 f64s from mapped region into fresh f64-vec (subtag 56).
xa_air_rt_w1u_fd_mmap_read_f64_vec_routine() ->
    [
        routine,
        "rt_b_fd_mmap_read_f64_vec",
        [[handle_v, val], [boff_v, val], [count_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 2],
        [
            'if',
            [
                'or',
                ['!=', ['and', ['val->i64', handle_v], 7], 0],
                ['!=', ['and', ['val->i64', boff_v], 7], 0],
                ['!=', ['and', ['val->i64', count_v], 7], 0]
            ],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [handle, i64, [sar, ['val->i64', handle_v], 3]],
                [boff, i64, [sar, ['val->i64', boff_v], 3]],
                [count, i64, [sar, ['val->i64', count_v], 3]]
            ],
            [
                'if',
                ['or', ['<=', handle, 0], ['<', boff, 0], ['<', count, 0], ['u>', count, 8388608]],
                [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
            ],
            [
                'let',
                [[nbytes, i64, [shl, count, 3]]],
                [
                    'if',
                    ['==', [call, "rt_w1u_check_range", handle, boff, nbytes], 0],
                    [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [[totb, i64, ['+', 16, nbytes]], [p, i64, [call, "rt_alloc", totb]], [pp, ptr, ['i64->ptr', p]]],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 56]],
                    [store, i64, pp, 8, count],
                    [
                        'let',
                        [[fv, val, ['i64->val', ['or', p, 5]]]],
                        ['if', ['==', nbytes, 0], [ret, fv]],
                        [
                            'let',
                            [[info, ptr, [alloca, 8]]],
                            [
                                'let',
                                [[base, i64, [call, "rt_w1u_acquire_reader", handle, info]]],
                                ['if', ['==', base, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                                [
                                    'let',
                                    [[mlen, i64, [load, i64, info, 0]]],
                                    [
                                        'if',
                                        ['or', ['u>', boff, mlen], ['u>', nbytes, ['-', mlen, boff]]],
                                        [
                                            progn,
                                            ['call-void', "rt_w1u_release_reader", handle],
                                            ['call-void', "rt_w1s_io_err"],
                                            [ret, [nil]]
                                        ]
                                    ],
                                    [
                                        memcpy,
                                        ['i64->ptr', ['+', ['-', ['val->i64', fv], 5], 16]],
                                        ['i64->ptr', ['+', base, boff]],
                                        nbytes
                                    ],
                                    ['call-void', "rt_w1u_release_reader", handle],
                                    [ret, fv]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% uring-probe: test Linux io_uring availability by attempting io_uring_setup and closing.
xa_air_rt_w1u_uring_probe_routine() ->
    [
        routine,
        "rt_b_uring_probe",
        nil,
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 2],
        [
            'let',
            [[params, ptr, [alloca, 120]]],
            [memset, params, [trunc, i8, 0], 120],
            [
                'let',
                [[fd, i64, [sys, io_uring_setup, 8, ['ptr->i64', params]]]],
                [
                    'if',
                    ['>=', fd, 0],
                    [progn, ['sys-void', close, fd], [ret, ['fix-word', [shl, 1, 3]]]],
                    [ret, ['fix-word', 0]]
                ]
            ]
        ]
    ].

%% Internal: perform pwrite64 batch with EINTR/short-write loops and optional fdatasync.
xa_air_rt_w1u_pwrite_fallback_routine() ->
    [
        routine,
        "rt_w1u_pwrite_fallback",
        [[fd, i64], [n, i64], [bufs_arr, i64], [offs_arr, i64], [lens_arr, i64], [do_sync, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [[total, i64, 0], [i, i64, 0]],
            [
                while,
                ['<', i, n],
                [
                    'let*',
                    [
                        [buf, i64, [load, i64, ['i64->ptr', ['+', bufs_arr, ['*', i, 8]]], 0]],
                        [slen, i64, [load, i64, ['i64->ptr', ['+', lens_arr, ['*', i, 8]]], 0]],
                        [foff, i64, [load, i64, ['i64->ptr', ['+', offs_arr, ['*', i, 8]]], 0]],
                        [done, i64, 0]
                    ],
                    [
                        while,
                        ['<', done, slen],
                        [
                            'let',
                            [[rc, i64, [sys, pwrite64, fd, ['+', buf, done], ['-', slen, done], ['+', foff, done]]]],
                            ['if', ['==', rc, -4], [continue]],
                            ['if', ['<=', rc, 0], [ret, ['if', ['<', rc, 0], rc, -5]]],
                            ['set!', done, ['+', done, rc]]
                        ]
                    ],
                    ['set!', total, ['+', total, done]]
                ],
                ['set!', i, ['+', i, 1]]
            ],
            [
                'if',
                ['!=', do_sync, 0],
                [
                    'let',
                    [[rc, i64, -4]],
                    [while, ['==', rc, -4], ['set!', rc, [sys, fdatasync, fd]]],
                    ['if', ['<', rc, 0], [ret, rc]]
                ]
            ],
            [ret, total]
        ]
    ].

%% Internal: perform pread64 batch with EINTR/short-read loops.
xa_air_rt_w1u_pread_fallback_routine() ->
    [
        routine,
        "rt_w1u_pread_fallback",
        [[fd, i64], [n, i64], [bufs_arr, i64], [lens_arr, i64], [offs_arr, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [[i, i64, 0]],
            [
                while,
                ['<', i, n],
                [
                    'let*',
                    [
                        [buf, i64, [load, i64, ['i64->ptr', ['+', bufs_arr, ['*', i, 8]]], 0]],
                        [rlen, i64, [load, i64, ['i64->ptr', ['+', lens_arr, ['*', i, 8]]], 0]],
                        [foff, i64, [load, i64, ['i64->ptr', ['+', offs_arr, ['*', i, 8]]], 0]],
                        [done, i64, 0]
                    ],
                    [
                        while,
                        ['<', done, rlen],
                        [
                            'let',
                            [[rc, i64, [sys, pread64, fd, ['+', buf, done], ['-', rlen, done], ['+', foff, done]]]],
                            ['if', ['==', rc, -4], [continue]],
                            ['if', ['<', rc, 0], [ret, rc]],
                            ['if', ['==', rc, 0], [break]],
                            ['set!', done, ['+', done, rc]]
                        ]
                    ],
                    [store, i64, ['i64->ptr', ['+', lens_arr, ['*', i, 8]]], 0, done]
                ],
                ['set!', i, ['+', i, 1]]
            ],
            [ret, 0]
        ]
    ].

%% Internal: real Linux io_uring SQE/CQE batch submission (IORING_OP_WRITE=23 / IORING_OP_READ=22 + FSYNC),
%% with transparent fallback to pwrite64/pread64 if io_uring_setup fails or any CQE is short.
xa_air_rt_w1u_uring_submit_routine() ->
    [
        routine,
        "rt_w1u_uring_submit",
        [
            [fd, i64],
            [n, i64],
            [bufs_arr, i64],
            [offs_arr, i64],
            [lens_arr, i64],
            [do_sync, i64],
            [is_write, i64]
        ],
        '->',
        [i64],
        [attrs, noguard],
        ['if', ['u>', fd, 2147483647], [ret, -9]],
        [
            'let',
            [[params, ptr, [alloca, 120]]],
            [memset, params, [trunc, i8, 0], 120],
            [
                'let*',
                [
                    [req_q, i64, ['if', ['<', n, 8], 8, n]],
                    [ring_fd, i64, [sys, io_uring_setup, req_q, ['ptr->i64', params]]]
                ],
                [
                    'if',
                    ['<', ring_fd, 0],
                    [
                        ret,
                        [
                            'if',
                            ['!=', is_write, 0],
                            [call, "rt_w1u_pwrite_fallback", fd, n, bufs_arr, offs_arr, lens_arr, do_sync],
                            [call, "rt_w1u_pread_fallback", fd, n, bufs_arr, lens_arr, offs_arr]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [sq_ent, i64, [zext, i64, [load, i32, params, 0]]],
                        [cq_ent, i64, [zext, i64, [load, i32, params, 4]]],
                        [feats, i64, [zext, i64, [load, i32, params, 20]]],
                        [sq_off_tail, i64, [zext, i64, [load, i32, params, 44]]],
                        [sq_off_mask, i64, [zext, i64, [load, i32, params, 48]]],
                        [sq_off_arr, i64, [zext, i64, [load, i32, params, 64]]],
                        [cq_off_head, i64, [zext, i64, [load, i32, params, 80]]],
                        [cq_off_tail, i64, [zext, i64, [load, i32, params, 84]]],
                        [cq_off_mask, i64, [zext, i64, [load, i32, params, 88]]],
                        [cq_off_cqes, i64, [zext, i64, [load, i32, params, 100]]],
                        [sring_sz, i64, ['+', sq_off_arr, [shl, sq_ent, 2]]],
                        [cring_sz, i64, ['+', cq_off_cqes, [shl, cq_ent, 4]]],
                        [single_mm, i64, ['and', feats, 1]],
                        [
                            map_s_sz,
                            i64,
                            ['if', ['and', ['!=', single_mm, 0], ['>', cring_sz, sring_sz]], cring_sz, sring_sz]
                        ],
                        [sq_ptr, i64, [sys, mmap, 0, map_s_sz, 3, 32769, ring_fd, 0]],
                        [
                            cq_ptr,
                            i64,
                            [
                                'if',
                                ['<', sq_ptr, 0],
                                -1,
                                ['if', ['!=', single_mm, 0], sq_ptr, [sys, mmap, 0, cring_sz, 3, 32769, ring_fd, 134217728]]
                            ]
                        ],
                        [sqes_sz, i64, [shl, sq_ent, 6]],
                        [sqes_ptr, i64, ['if', ['<', cq_ptr, 0], -1, [sys, mmap, 0, sqes_sz, 3, 32769, ring_fd, 268435456]]]
                    ],
                    [
                        'if',
                        ['or', ['<', sq_ptr, 0], ['<', cq_ptr, 0], ['<', sqes_ptr, 0]],
                        [
                            progn,
                            ['if', ['>=', sqes_ptr, 0], ['sys-void', munmap, sqes_ptr, sqes_sz]],
                            ['if', ['and', ['>=', cq_ptr, 0], ['==', single_mm, 0]], ['sys-void', munmap, cq_ptr, cring_sz]],
                            ['if', ['>=', sq_ptr, 0], ['sys-void', munmap, sq_ptr, map_s_sz]],
                            ['sys-void', close, ring_fd],
                            [
                                ret,
                                [
                                    'if',
                                    ['!=', is_write, 0],
                                    [call, "rt_w1u_pwrite_fallback", fd, n, bufs_arr, offs_arr, lens_arr, do_sync],
                                    [call, "rt_w1u_pread_fallback", fd, n, bufs_arr, lens_arr, offs_arr]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [sq_mask, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', sq_ptr, sq_off_mask]], 0]]],
                            [sq_tail, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', sq_ptr, sq_off_tail]], 0]]],
                            [op_code, i64, ['if', ['!=', is_write, 0], 23, 22]],
                            [i, i64, 0]
                        ],
                        [
                            while,
                            ['<', i, n],
                            [
                                'let*',
                                [
                                    [idx, i64, ['and', ['+', sq_tail, i], sq_mask]],
                                    [sqe, ptr, ['i64->ptr', ['+', sqes_ptr, [shl, idx, 6]]]],
                                    [buf, i64, [load, i64, ['i64->ptr', ['+', bufs_arr, ['*', i, 8]]], 0]],
                                    [slen, i64, [load, i64, ['i64->ptr', ['+', lens_arr, ['*', i, 8]]], 0]],
                                    [foff, i64, [load, i64, ['i64->ptr', ['+', offs_arr, ['*', i, 8]]], 0]]
                                ],
                                [memset, sqe, [trunc, i8, 0], 64],
                                [store, i8, sqe, 0, [trunc, i8, op_code]],
                                [store, i32, sqe, 4, [trunc, i32, fd]],
                                [store, i64, sqe, 8, foff],
                                [store, i64, sqe, 16, buf],
                                [store, i32, sqe, 24, [trunc, i32, slen]],
                                [store, i64, sqe, 32, i],
                                [store, i32, ['i64->ptr', ['+', sq_ptr, ['+', sq_off_arr, [shl, idx, 2]]]], 0, [trunc, i32, idx]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        ['store-rel', i32, ['i64->ptr', ['+', sq_ptr, sq_off_tail]], 0, [trunc, i32, ['+', sq_tail, n]]],
                        [
                            'let*',
                            [[erc, i64, -4], [got, i64, 0], [total, i64, 0], [err_rc, i64, 0]],
                            [
                                while,
                                ['<', got, n],
                                ['set!', erc, [sys, io_uring_enter, ring_fd, ['if', ['==', got, 0], n, 0], ['-', n, got], 1, 0, 0]],
                                ['if', ['==', erc, -4], [continue]],
                                ['if', ['<', erc, 0], [progn, ['set!', err_rc, erc], [break]]],
                                [
                                    'let*',
                                    [
                                        [cq_mask, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', cq_ptr, cq_off_mask]], 0]]],
                                        [cq_head, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', cq_ptr, cq_off_head]], 0]]],
                                        [cq_tail, i64, [zext, i64, ['load-acq', i32, ['i64->ptr', ['+', cq_ptr, cq_off_tail]], 0]]]
                                    ],
                                    [
                                        while,
                                        ['!=', cq_head, cq_tail],
                                        [
                                            'let*',
                                            [
                                                [cidx, i64, ['and', cq_head, cq_mask]],
                                                [cqe, ptr, ['i64->ptr', ['+', cq_ptr, ['+', cq_off_cqes, [shl, cidx, 4]]]]],
                                                [ud, i64, [load, i64, cqe, 0]],
                                                [res, i64, [sext, i64, [load, i32, cqe, 8]]]
                                            ],
                                            [
                                                'if',
                                                ['<', res, 0],
                                                ['if', ['==', err_rc, 0], ['set!', err_rc, res]],
                                                [
                                                    'if',
                                                    ['!=', is_write, 0],
                                                    [
                                                        'let*',
                                                        [
                                                            [want, i64, [load, i64, ['i64->ptr', ['+', lens_arr, ['*', ud, 8]]], 0]],
                                                            [done, i64, res],
                                                            [buf, i64, [load, i64, ['i64->ptr', ['+', bufs_arr, ['*', ud, 8]]], 0]],
                                                            [foff, i64, [load, i64, ['i64->ptr', ['+', offs_arr, ['*', ud, 8]]], 0]]
                                                        ],
                                                        [
                                                            while,
                                                            ['<', done, want],
                                                            [
                                                                'let',
                                                                [[wrc, i64, [sys, pwrite64, fd, ['+', buf, done], ['-', want, done], ['+', foff, done]]]],
                                                                ['if', ['==', wrc, -4], [continue]],
                                                                ['if', ['<=', wrc, 0], [progn, ['set!', err_rc, ['if', ['<', wrc, 0], wrc, -5]], [break]]],
                                                                ['set!', done, ['+', done, wrc]]
                                                            ]
                                                        ],
                                                        ['set!', total, ['+', total, done]]
                                                    ],
                                                    [
                                                        'let*',
                                                        [
                                                            [want, i64, [load, i64, ['i64->ptr', ['+', lens_arr, ['*', ud, 8]]], 0]],
                                                            [done, i64, res],
                                                            [buf, i64, [load, i64, ['i64->ptr', ['+', bufs_arr, ['*', ud, 8]]], 0]],
                                                            [foff, i64, [load, i64, ['i64->ptr', ['+', offs_arr, ['*', ud, 8]]], 0]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['and', ['>', res, 0], ['<', res, want]],
                                                            [
                                                                while,
                                                                ['<', done, want],
                                                                [
                                                                    'let',
                                                                    [[rrc, i64, [sys, pread64, fd, ['+', buf, done], ['-', want, done], ['+', foff, done]]]],
                                                                    ['if', ['==', rrc, -4], [continue]],
                                                                    ['if', ['<', rrc, 0], [progn, ['set!', err_rc, rrc], [break]]],
                                                                    ['if', ['==', rrc, 0], [break]],
                                                                    ['set!', done, ['+', done, rrc]]
                                                                ]
                                                            ]
                                                        ],
                                                        [store, i64, ['i64->ptr', ['+', lens_arr, ['*', ud, 8]]], 0, done]
                                                    ]
                                                ]
                                            ],
                                            ['set!', cq_head, ['+', cq_head, 1]],
                                            ['set!', got, ['+', got, 1]]
                                        ]
                                    ],
                                    ['store-rel', i32, ['i64->ptr', ['+', cq_ptr, cq_off_head]], 0, [trunc, i32, cq_head]]
                                ]
                            ],
                            ['sys-void', munmap, sqes_ptr, sqes_sz],
                            ['if', ['==', single_mm, 0], ['sys-void', munmap, cq_ptr, cring_sz]],
                            ['sys-void', munmap, sq_ptr, map_s_sz],
                            ['sys-void', close, ring_fd],
                            ['if', ['<', err_rc, 0], [ret, err_rc]],
                            [
                                'if',
                                ['and', ['!=', is_write, 0], ['!=', do_sync, 0]],
                                [
                                    'let',
                                    [[frc, i64, -4]],
                                    [while, ['==', frc, -4], ['set!', frc, [sys, fdatasync, fd]]],
                                    ['if', ['<', frc, 0], [ret, frc]]
                                ]
                            ],
                            [ret, ['if', ['!=', is_write, 0], total, 0]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Check vec tag (5) and header kind (104), returning payload pointer or 0 on mismatch.
xa_air_rt_w1u_check_vec_routine() ->
    [
        routine,
        "rt_w1u_check_vec",
        [[v, val], [out, ptr]],
        '->',
        [i64],
        [attrs, noguard],
        ['if', ['!=', ['and', ['val->i64', v], 7], 5], [ret, 0]],
        [
            'let*',
            [
                [p, i64, ['-', ['val->i64', v], 5]],
                [hdr, i64, [load, i64, ['i64->ptr', p], 0]],
                [kind, i64, ['and', hdr, 248]]
            ],
            ['if', ['!=', kind, 104], [ret, 0]],
            ['let', [[n, i64, [load, i64, ['i64->ptr', p], 8]]], [store, i64, out, 0, n], [ret, ['+', p, 16]]]
        ]
    ].

%% uring-batch-pwrite-sync: validates vec inputs, submits via real io_uring (with pwrite64 fallback).
%% Uses 768 B stack scratch for <=32 entries and mmap scratch for 33..1024 entries (green-actor stack safe).
xa_air_rt_w1u_uring_batch_pwrite_routine() ->
    [
        routine,
        "rt_b_uring_batch_pwrite_sync",
        [[fd_v, val], [bufs_v, val], [offs_v, val], [sync_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 4],
        [
            'if',
            ['or', ['!=', ['and', ['val->i64', fd_v], 7], 0], ['!=', ['and', ['val->i64', sync_v], 7], 0]],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [fd, i64, [sar, ['val->i64', fd_v], 3]],
                [do_sync, i64, [sar, ['val->i64', sync_v], 3]],
                [binfo, ptr, [alloca, 8]],
                [oinfo, ptr, [alloca, 8]],
                [bufs_data, i64, [call, "rt_w1u_check_vec", bufs_v, binfo]],
                [offs_data, i64, [call, "rt_w1u_check_vec", offs_v, oinfo]]
            ],
            [
                'if',
                ['or', ['==', bufs_data, 0], ['==', offs_data, 0]],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1u_bad_vec"]], [ret, [nil]]]
            ],
            [
                'let*',
                [[bn, i64, [load, i64, binfo, 0]], [on, i64, [load, i64, oinfo, 0]]],
                [
                    'if',
                    ['!=', bn, on],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1u_bad_vec"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['u>', bn, 1024],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1u_max_batch"]], [ret, [nil]]]
                ],
                ['if', ['==', bn, 0], [ret, ['fix-word', 0]]],
                [
                    'let*',
                    [
                        [small_scr, ptr, [alloca, 768]],
                        [use_mm, i64, ['if', ['>', bn, 32], 1, 0]],
                        [mm_ptr, i64, ['if', ['!=', use_mm, 0], [call, "rt_w1s_mmap_anon", 24576, 0], 0]]
                    ],
                    [
                        'if',
                        ['and', ['!=', use_mm, 0], ['<', mm_ptr, 0]],
                        [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [
                            [base_s, i64, ['if', ['!=', use_mm, 0], mm_ptr, ['ptr->i64', small_scr]]],
                            [stride, i64, ['if', ['!=', use_mm, 0], 8192, 256]],
                            [bufs_arr, i64, base_s],
                            [offs_arr, i64, ['+', base_s, stride]],
                            [lens_arr, i64, ['+', base_s, ['*', stride, 2]]],
                            [bp, i64, ['+', ['-', ['val->i64', bufs_v], 5], 16]],
                            [op, i64, ['+', ['-', ['val->i64', offs_v], 5], 16]],
                            [i, i64, 0]
                        ],
                        [
                            while,
                            ['<', i, bn],
                            [
                                'let*',
                                [
                                    [bv, val, [load, val, ['i64->ptr', bp], ['*', i, 8]]],
                                    [ov, val, [load, val, ['i64->ptr', op], ['*', i, 8]]]
                                ],
                                [
                                    'if',
                                    ['!=', ['and', ['val->i64', bv], 7], 2],
                                    [
                                        progn,
                                        ['if', ['!=', use_mm, 0], ['sys-void', munmap, mm_ptr, 24576]],
                                        ['call-void', "rt_fatal_str", [data, "rt_d_w1u_bad_strv"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', ['and', ['val->i64', ov], 7], 0],
                                    [
                                        progn,
                                        ['if', ['!=', use_mm, 0], ['sys-void', munmap, mm_ptr, 24576]],
                                        ['call-void', "rt_err_not_num"],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [off_i, i64, [sar, ['val->i64', ov], 3]],
                                        [s_obj, i64, ['-', ['val->i64', bv], 2]],
                                        [s_len, i64, [load, i64, ['i64->ptr', s_obj], 8]],
                                        [s_buf, i64, ['+', s_obj, 16]]
                                    ],
                                    [
                                        'if',
                                        ['<', off_i, 0],
                                        [
                                            progn,
                                            ['if', ['!=', use_mm, 0], ['sys-void', munmap, mm_ptr, 24576]],
                                            ['call-void', "rt_w1s_io_err"],
                                            [ret, [nil]]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ['+', bufs_arr, ['*', i, 8]]], 0, s_buf],
                                    [store, i64, ['i64->ptr', ['+', offs_arr, ['*', i, 8]]], 0, off_i],
                                    [store, i64, ['i64->ptr', ['+', lens_arr, ['*', i, 8]]], 0, s_len]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [
                            'let',
                            [[rc, i64, [call, "rt_w1u_uring_submit", fd, bn, bufs_arr, offs_arr, lens_arr, do_sync, 1]]],
                            ['if', ['!=', use_mm, 0], ['sys-void', munmap, mm_ptr, 24576]],
                            [ret, ['fix-word', [shl, rc, 3]]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% uring-batch-pread-u8: GC-safe batch pread via real io_uring (with pread64 fallback).
%% Pre-allocates rooted nil output vec (kind 104) via rt_alloc, populates u8-vec elements with write barrier,
%% and uses compact 768 B stack scratch for <=32 entries (mmap scratch for 33..1024 entries).
xa_air_rt_w1u_uring_batch_pread_u8_routine() ->
    [
        routine,
        "rt_b_uring_batch_pread_u8",
        [[fd_v, val], [lens_v, val], [offs_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 2],
        [
            'if',
            ['!=', ['and', ['val->i64', fd_v], 7], 0],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [linfo, ptr, [alloca, 8]],
                [oinfo, ptr, [alloca, 8]],
                [lens_data, i64, [call, "rt_w1u_check_vec", lens_v, linfo]],
                [offs_data, i64, [call, "rt_w1u_check_vec", offs_v, oinfo]]
            ],
            [
                'if',
                ['or', ['==', lens_data, 0], ['==', offs_data, 0]],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1u_bad_vec"]], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [fd, i64, [sar, ['val->i64', fd_v], 3]],
                    [ln, i64, [load, i64, linfo, 0]],
                    [on, i64, [load, i64, oinfo, 0]]
                ],
                [
                    'if',
                    ['!=', ln, on],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1u_bad_vec"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['u>', ln, 1024],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1u_max_batch"]], [ret, [nil]]]
                ],
                ['if', ['==', ln, 0], [ret, [call, "rt_b_vec", 0, ['i64->ptr', 0]]]],
                [
                    'let*',
                    [[total, i64, 0], [vi, i64, 0]],
                    [
                        while,
                        ['<', vi, ln],
                        [
                            'let*',
                            [
                                [lp, i64, ['+', ['-', ['val->i64', lens_v], 5], 16]],
                                [op, i64, ['+', ['-', ['val->i64', offs_v], 5], 16]],
                                [lv, val, [load, val, ['i64->ptr', lp], ['*', vi, 8]]],
                                [ov, val, [load, val, ['i64->ptr', op], ['*', vi, 8]]]
                            ],
                            [
                                'if',
                                ['or', ['!=', ['and', ['val->i64', lv], 7], 0], ['!=', ['and', ['val->i64', ov], 7], 0]],
                                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                            ],
                            [
                                'let*',
                                [[rlen, i64, [sar, ['val->i64', lv], 3]], [roff, i64, [sar, ['val->i64', ov], 3]]],
                                [
                                    'if',
                                    ['or', ['<', rlen, 0], ['<', roff, 0]],
                                    [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                                ],
                                ['set!', total, ['+', total, rlen]],
                                ['if', ['u>', total, 67108864], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]]
                            ]
                        ],
                        ['set!', vi, ['+', vi, 1]]
                    ],
                    [
                        'let*',
                        [
                            [vtot, i64, ['+', 16, [shl, ln, 3]]],
                            [vp, i64, [call, "rt_alloc", vtot]],
                            [vpp, ptr, ['i64->ptr', vp]]
                        ],
                        [store, i64, vpp, 0, ['or', [shl, vtot, 8], 104]],
                        [store, i64, vpp, 8, ln],
                        [
                            'let',
                            [[ni, i64, 0]],
                            [
                                while,
                                ['<', ni, ln],
                                [store, val, vpp, ['+', 16, ['*', ni, 8]], [nil]],
                                ['set!', ni, ['+', ni, 1]]
                            ]
                        ],
                        [
                            'let',
                            [[out_v, val, ['i64->val', ['or', vp, 5]]]],
                            [
                                'let',
                                [[ai, i64, 0]],
                                [
                                    while,
                                    ['<', ai, ln],
                                    [
                                        'let*',
                                        [
                                            [lp2, i64, ['+', ['-', ['val->i64', lens_v], 5], 16]],
                                            [lv2, val, [load, val, ['i64->ptr', lp2], ['*', ai, 8]]],
                                            [rlen2, i64, [sar, ['val->i64', lv2], 3]],
                                            [u8v, val, [call, "rt_b_u8_vec_make", ['fix-word', [shl, rlen2, 3]], ['fix-word', 0]]],
                                            [out_p, i64, ['+', ['-', ['val->i64', out_v], 5], 16]],
                                            [slot_addr, i64, ['+', out_p, ['*', ai, 8]]]
                                        ],
                                        [store, val, ['i64->ptr', slot_addr], 0, u8v],
                                        ['call-void', "rt_rem_slot", slot_addr, ['val->i64', u8v]]
                                    ],
                                    ['set!', ai, ['+', ai, 1]]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [small_scr, ptr, [alloca, 768]],
                                    [use_mm, i64, ['if', ['>', ln, 32], 1, 0]],
                                    [mm_ptr, i64, ['if', ['!=', use_mm, 0], [call, "rt_w1s_mmap_anon", 24576, 0], 0]]
                                ],
                                [
                                    'if',
                                    ['and', ['!=', use_mm, 0], ['<', mm_ptr, 0]],
                                    [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                                ],
                                [
                                    'let*',
                                    [
                                        [base_s, i64, ['if', ['!=', use_mm, 0], mm_ptr, ['ptr->i64', small_scr]]],
                                        [stride, i64, ['if', ['!=', use_mm, 0], 8192, 256]],
                                        [bufs_arr, i64, base_s],
                                        [lens_arr, i64, ['+', base_s, stride]],
                                        [offs_arr, i64, ['+', base_s, ['*', stride, 2]]],
                                        [bi, i64, 0]
                                    ],
                                    [
                                        while,
                                        ['<', bi, ln],
                                        [
                                            'let*',
                                            [
                                                [out_p, i64, ['+', ['-', ['val->i64', out_v], 5], 16]],
                                                [u8v, val, [load, val, ['i64->ptr', out_p], ['*', bi, 8]]],
                                                [dst, i64, ['+', ['-', ['val->i64', u8v], 5], 16]],
                                                [lp3, i64, ['+', ['-', ['val->i64', lens_v], 5], 16]],
                                                [op3, i64, ['+', ['-', ['val->i64', offs_v], 5], 16]],
                                                [lv3, val, [load, val, ['i64->ptr', lp3], ['*', bi, 8]]],
                                                [ov3, val, [load, val, ['i64->ptr', op3], ['*', bi, 8]]],
                                                [rlen3, i64, [sar, ['val->i64', lv3], 3]],
                                                [roff3, i64, [sar, ['val->i64', ov3], 3]]
                                            ],
                                            [store, i64, ['i64->ptr', ['+', bufs_arr, ['*', bi, 8]]], 0, dst],
                                            [store, i64, ['i64->ptr', ['+', lens_arr, ['*', bi, 8]]], 0, rlen3],
                                            [store, i64, ['i64->ptr', ['+', offs_arr, ['*', bi, 8]]], 0, roff3]
                                        ],
                                        ['set!', bi, ['+', bi, 1]]
                                    ],
                                    [
                                        'let',
                                        [[rc, i64, [call, "rt_w1u_uring_submit", fd, ln, bufs_arr, offs_arr, lens_arr, 0, 0]]],
                                        [
                                            'if',
                                            ['<', rc, 0],
                                            [
                                                progn,
                                                ['if', ['!=', use_mm, 0], ['sys-void', munmap, mm_ptr, 24576]],
                                                ['call-void', "rt_w1s_io_err"],
                                                [ret, [nil]]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[ui, i64, 0]],
                                            [
                                                while,
                                                ['<', ui, ln],
                                                [
                                                    'let*',
                                                    [
                                                        [out_p2, i64, ['+', ['-', ['val->i64', out_v], 5], 16]],
                                                        [u8v2, val, [load, val, ['i64->ptr', out_p2], ['*', ui, 8]]],
                                                        [actual, i64, [load, i64, ['i64->ptr', ['+', lens_arr, ['*', ui, 8]]], 0]]
                                                    ],
                                                    [store, i64, ['i64->ptr', ['-', ['val->i64', u8v2], 5]], 8, actual]
                                                ],
                                                ['set!', ui, ['+', ui, 1]]
                                            ]
                                        ],
                                        ['if', ['!=', use_mm, 0], ['sys-void', munmap, mm_ptr, 24576]],
                                        [ret, out_v]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Assembles all uring/mmap routines for the runtime linker.
xa_air_rt_w1u_routines() ->
    [
        xa_air_rt_w1u_lock_routine(),
        xa_air_rt_w1u_unlock_routine(),
        xa_air_rt_w1u_slot_addr_routine(),
        xa_air_rt_w1u_fd_mmap_ro_routine(),
        xa_air_rt_w1u_handle_decode_routine(),
        xa_air_rt_w1u_fd_munmap_routine(),
        xa_air_rt_w1u_fd_mmap_len_routine(),
        xa_air_rt_w1u_check_range_routine(),
        xa_air_rt_w1u_acquire_reader_routine(),
        xa_air_rt_w1u_release_reader_routine(),
        xa_air_rt_w1u_fd_mmap_read_u8_routine(),
        xa_air_rt_w1u_fd_mmap_read_i64_routine(),
        xa_air_rt_w1u_fd_mmap_read_i64_vec_routine(),
        xa_air_rt_w1u_fd_mmap_read_f64_vec_routine(),
        xa_air_rt_w1u_uring_probe_routine(),
        xa_air_rt_w1u_pwrite_fallback_routine(),
        xa_air_rt_w1u_pread_fallback_routine(),
        xa_air_rt_w1u_uring_submit_routine(),
        xa_air_rt_w1u_check_vec_routine(),
        xa_air_rt_w1u_uring_batch_pwrite_routine(),
        xa_air_rt_w1u_uring_batch_pread_u8_routine()
    ].

