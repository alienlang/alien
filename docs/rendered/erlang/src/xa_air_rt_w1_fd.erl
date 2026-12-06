% [Alien pure view (erlang) | 15 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1f_data/0, xa_air_rt_w1f_open_flags_routine/0, xa_air_rt_w1f_fd_open_routine/0, xa_air_rt_w1f_fd_close_routine/0, xa_air_rt_w1f_fd_size_routine/0, xa_air_rt_w1f_fd_pread_routine/0, xa_air_rt_w1f_fd_pwrite_routine/0, xa_air_rt_w1f_fd_write_append_routine/0, xa_air_rt_w1f_fd_pread_u8_routine/0, xa_air_rt_w1f_fd_pwrite_u8_routine/0, xa_air_rt_w1f_fd_fdatasync_routine/0, xa_air_rt_w1f_fd_ftruncate_routine/0, xa_air_rt_w1f_fd_fsync_dir_routine/0, xa_air_rt_w1f_fd_flock_routine/0, xa_air_rt_w1f_routines/0]).

%% Returns static data forms for fd I/O error messages.
xa_air_rt_w1f_data() ->
    [[data, "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"]].

%% Translate portable Alien open-flags bitmask to Linux kernel flags, always OR-ing O_CLOEXEC.
%% Portable: 0=RDONLY 1=WRONLY 2=RDWR 4=CREAT 8=EXCL 16=TRUNC 32=APPEND 64=NOFOLLOW.
xa_air_rt_w1f_open_flags_routine() ->
    [
        routine,
        "rt_w1f_flags",
        [[af, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [[mode, i64, ['and', af, 3]], [kf, i64, mode]],
            ['if', ['!=', ['and', af, 4], 0], ['set!', kf, ['or', kf, 64]]],
            ['if', ['!=', ['and', af, 8], 0], ['set!', kf, ['or', kf, 128]]],
            ['if', ['!=', ['and', af, 16], 0], ['set!', kf, ['or', kf, 512]]],
            ['if', ['!=', ['and', af, 32], 0], ['set!', kf, ['or', kf, 1024]]],
            [
                'if',
                ['!=', ['and', af, 64], 0],
                ['set!', kf, ['or', kf, ['if', ['==', ['arch-id'], 0], 131072, 32768]]]
            ],
            [ret, ['or', kf, ['if', ['==', ['arch-id'], 0], 524288, 524288]]]
        ]
    ].

%% Returns the fd-open builtin routine: opens a file by path with portable flags, returns fd or -errno.
xa_air_rt_w1f_fd_open_routine() ->
    [
        routine,
        "rt_b_fd_open",
        [[path, val], [flags, val], [mode, val]],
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
            ['or', ['!=', ['and', ['val->i64', flags], 7], 0], ['!=', ['and', ['val->i64', mode], 7], 0]],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        ['call-void', "rt_w1s_str_check_no_nul", path],
        [
            'let*',
            [
                [af, i64, [sar, ['val->i64', flags], 3]],
                [am, i64, [sar, ['val->i64', mode], 3]],
                [kf, i64, [call, "rt_w1f_flags", af]],
                [cpath, i64, ['+', ['-', ['val->i64', path], 2], 16]],
                [rc, i64, -4]
            ],
            [while, ['==', rc, -4], ['set!', rc, [sys, openat, -100, cpath, kf, am]]],
            [ret, ['fix-word', [shl, rc, 3]]]
        ]
    ].

%% Returns fd-close routine: closes an open fd, returns 0 or -errno.
xa_air_rt_w1f_fd_close_routine() ->
    [
        routine,
        "rt_b_fd_close",
        [[fd_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 4],
        [
            'if',
            ['!=', ['and', ['val->i64', fd_v], 7], 0],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let',
            [[fd, i64, [sar, ['val->i64', fd_v], 3]]],
            ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
            ['let', [[rc, i64, [sys, close, fd]]], [ret, ['fix-word', [shl, rc, 3]]]]
        ]
    ].

%% Returns fd-size routine: fstat on open fd to get st_size, returns size or -errno.
xa_air_rt_w1f_fd_size_routine() ->
    [
        routine,
        "rt_b_fd_size",
        [[fd_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 2],
        [
            'if',
            ['!=', ['and', ['val->i64', fd_v], 7], 0],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let',
            [[fd, i64, [sar, ['val->i64', fd_v], 3]]],
            ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
            [
                'let*',
                [[st, ptr, [alloca, 48]], [rc, i64, [call, "rt_w1s_stat_fd", fd, st]]],
                ['if', ['<', rc, 0], [ret, ['fix-word', [shl, rc, 3]]]],
                ['let', [[fsize, i64, [load, i64, st, 8]]], [ret, ['fix-word', [shl, fsize, 3]]]]
            ]
        ]
    ].

%% Returns fd-pread routine: positional read of up to len bytes, returns string.
xa_air_rt_w1f_fd_pread_routine() ->
    [
        routine,
        "rt_b_fd_pread",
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
                [rlen, i64, [sar, ['val->i64', len_v], 3]],
                [off, i64, [sar, ['val->i64', off_v], 3]]
            ],
            [
                'if',
                ['or', ['<', off, 0], ['u>', fd, 2147483647]],
                [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
            ],
            ['if', ['<', rlen, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
            ['if', ['==', rlen, 0], [ret, [data, "rt_d_empty"]]],
            ['if', ['u>', rlen, 67108864], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
            [
                'let*',
                [
                    [out, val, [call, "rt_str_alloc", rlen]],
                    [buf, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                    [done, i64, 0]
                ],
                [
                    while,
                    ['<', done, rlen],
                    [
                        'let',
                        [[rc, i64, [sys, pread64, fd, ['+', buf, done], ['-', rlen, done], ['+', off, done]]]],
                        ['if', ['==', rc, -4], [continue]],
                        ['if', ['<', rc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                        ['if', ['==', rc, 0], [break]],
                        ['set!', done, ['+', done, rc]]
                    ]
                ],
                [
                    'let',
                    [[oo, i64, ['-', ['val->i64', out], 2]]],
                    [store, i64, ['i64->ptr', oo], 8, done],
                    [store, i8, ['i64->ptr', ['+', oo, 16]], done, [trunc, i8, 0]],
                    [ret, out]
                ]
            ]
        ]
    ].

%% Returns fd-pwrite routine: positional write of string data, returns bytes written or -errno.
xa_air_rt_w1f_fd_pwrite_routine() ->
    [
        routine,
        "rt_b_fd_pwrite",
        [[fd_v, val], [data_v, val], [off_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 4],
        [
            'if',
            ['!=', ['and', ['val->i64', data_v], 7], 2],
            [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
        ],
        [
            'if',
            ['or', ['!=', ['and', ['val->i64', fd_v], 7], 0], ['!=', ['and', ['val->i64', off_v], 7], 0]],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [fd, i64, [sar, ['val->i64', fd_v], 3]],
                [off, i64, [sar, ['val->i64', off_v], 3]],
                [co, i64, ['-', ['val->i64', data_v], 2]],
                [slen, i64, [load, i64, ['i64->ptr', co], 8]],
                [buf, i64, ['+', co, 16]],
                [done, i64, 0]
            ],
            ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
            [
                while,
                ['<', done, slen],
                [
                    'let',
                    [[rc, i64, [sys, pwrite64, fd, ['+', buf, done], ['-', slen, done], ['+', off, done]]]],
                    ['if', ['==', rc, -4], [continue]],
                    ['if', ['<', rc, 0], [ret, ['fix-word', [shl, rc, 3]]]],
                    ['if', ['==', rc, 0], [break]],
                    ['set!', done, ['+', done, rc]]
                ]
            ],
            [ret, ['fix-word', [shl, done, 3]]]
        ]
    ].

%% Returns fd-write-append routine: appends data via write(2) on O_APPEND fd, returns bytes or -errno.
xa_air_rt_w1f_fd_write_append_routine() ->
    [
        routine,
        "rt_b_fd_write_append",
        [[fd_v, val], [data_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 4],
        [
            'if',
            ['!=', ['and', ['val->i64', data_v], 7], 2],
            [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
        ],
        [
            'if',
            ['!=', ['and', ['val->i64', fd_v], 7], 0],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [fd, i64, [sar, ['val->i64', fd_v], 3]],
                [co, i64, ['-', ['val->i64', data_v], 2]],
                [slen, i64, [load, i64, ['i64->ptr', co], 8]],
                [buf, i64, ['+', co, 16]],
                [done, i64, 0]
            ],
            ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
            [
                while,
                ['<', done, slen],
                [
                    'let',
                    [[rc, i64, [sys, write, fd, ['+', buf, done], ['-', slen, done]]]],
                    ['if', ['==', rc, -4], [continue]],
                    ['if', ['<', rc, 0], [ret, ['fix-word', [shl, rc, 3]]]],
                    ['if', ['==', rc, 0], [break]],
                    ['set!', done, ['+', done, rc]]
                ]
            ],
            [ret, ['fix-word', [shl, done, 3]]]
        ]
    ].

%% Returns fd-pread-u8 routine: positional read into a fresh u8-vec.
xa_air_rt_w1f_fd_pread_u8_routine() ->
    [
        routine,
        "rt_b_fd_pread_u8",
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
                [rlen, i64, [sar, ['val->i64', len_v], 3]],
                [off, i64, [sar, ['val->i64', off_v], 3]]
            ],
            [
                'if',
                ['or', ['<', off, 0], ['<', rlen, 0], ['u>', fd, 2147483647]],
                [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
            ],
            ['if', ['==', rlen, 0], [ret, [call, "rt_b_u8_vec_make", ['fix-word', 0], ['fix-word', 0]]]],
            ['if', ['u>', rlen, 67108864], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
            [
                'let*',
                [
                    [u8v, val, [call, "rt_b_u8_vec_make", ['fix-word', [shl, rlen, 3]], ['fix-word', 0]]],
                    [base, i64, ['+', ['-', ['val->i64', u8v], 5], 16]],
                    [done, i64, 0]
                ],
                [
                    while,
                    ['<', done, rlen],
                    [
                        'let',
                        [[rc, i64, [sys, pread64, fd, ['+', base, done], ['-', rlen, done], ['+', off, done]]]],
                        ['if', ['==', rc, -4], [continue]],
                        ['if', ['<', rc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                        ['if', ['==', rc, 0], [break]],
                        ['set!', done, ['+', done, rc]]
                    ]
                ],
                [store, i64, ['i64->ptr', ['-', ['val->i64', u8v], 5]], 8, done],
                [ret, u8v]
            ]
        ]
    ].

%% Returns fd-pwrite-u8 routine: writes len bytes from u8-vec at buf-off to file at file-off.
xa_air_rt_w1f_fd_pwrite_u8_routine() ->
    [
        routine,
        "rt_b_fd_pwrite_u8",
        [[fd_v, val], [buf_v, val], [boff_v, val], [blen_v, val], [foff_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 4],
        [
            'let',
            [[bw, i64, ['val->i64', buf_v]]],
            [
                'if',
                ['!=', ['and', bw, 7], 5],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_u8v"]], [ret, [nil]]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', ['val->i64', fd_v], 7], 0],
                    ['!=', ['and', ['val->i64', boff_v], 7], 0],
                    ['!=', ['and', ['val->i64', blen_v], 7], 0],
                    ['!=', ['and', ['val->i64', foff_v], 7], 0]
                ],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let',
                [[vp, ptr, ['i64->ptr', ['-', bw, 5]]]],
                [
                    'if',
                    ['!=', ['and', [load, i64, vp, 0], 248], 248],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_u8v"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [vlen, i64, [load, i64, vp, 8]],
                        [fd, i64, [sar, ['val->i64', fd_v], 3]],
                        [boff, i64, [sar, ['val->i64', boff_v], 3]],
                        [blen, i64, [sar, ['val->i64', blen_v], 3]],
                        [foff, i64, [sar, ['val->i64', foff_v], 3]]
                    ],
                    [
                        'if',
                        ['or', ['<', boff, 0], ['<', blen, 0], ['u>', ['+', boff, blen], vlen]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
                    [
                        'let*',
                        [[base, i64, ['+', ['-', bw, 5], 16, boff]], [done, i64, 0]],
                        [
                            while,
                            ['<', done, blen],
                            [
                                'let',
                                [[rc, i64, [sys, pwrite64, fd, ['+', base, done], ['-', blen, done], ['+', foff, done]]]],
                                ['if', ['==', rc, -4], [continue]],
                                ['if', ['<', rc, 0], [ret, ['fix-word', [shl, rc, 3]]]],
                                ['if', ['==', rc, 0], [break]],
                                ['set!', done, ['+', done, rc]]
                            ]
                        ],
                        [ret, ['fix-word', [shl, done, 3]]]
                    ]
                ]
            ]
        ]
    ].

%% Returns fd-fdatasync routine: fdatasync syscall with EINTR retry, returns 0 or -errno.
xa_air_rt_w1f_fd_fdatasync_routine() ->
    [
        routine,
        "rt_b_fd_fdatasync",
        [[fd_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 4],
        [
            'if',
            ['!=', ['and', ['val->i64', fd_v], 7], 0],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [[fd, i64, [sar, ['val->i64', fd_v], 3]], [rc, i64, -4]],
            ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
            [while, ['==', rc, -4], ['set!', rc, [sys, fdatasync, fd]]],
            [ret, ['fix-word', [shl, rc, 3]]]
        ]
    ].

%% Returns fd-ftruncate routine: ftruncate syscall, returns 0 or -errno.
xa_air_rt_w1f_fd_ftruncate_routine() ->
    [
        routine,
        "rt_b_fd_ftruncate",
        [[fd_v, val], [sz_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 4],
        [
            'if',
            ['or', ['!=', ['and', ['val->i64', fd_v], 7], 0], ['!=', ['and', ['val->i64', sz_v], 7], 0]],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [[fd, i64, [sar, ['val->i64', fd_v], 3]], [sz, i64, [sar, ['val->i64', sz_v], 3]], [rc, i64, -4]],
            ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
            [while, ['==', rc, -4], ['set!', rc, [sys, ftruncate, fd, sz]]],
            [ret, ['fix-word', [shl, rc, 3]]]
        ]
    ].

%% Returns fd-fsync-dir routine: opens dir O_RDONLY|O_DIRECTORY|O_CLOEXEC, fsync, close.
xa_air_rt_w1f_fd_fsync_dir_routine() ->
    [
        routine,
        "rt_b_fd_fsync_dir",
        [[path, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 4],
        [
            'if',
            ['!=', ['and', ['val->i64', path], 7], 2],
            [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
        ],
        ['call-void', "rt_w1s_str_check_no_nul", path],
        [
            'let*',
            [
                [cpath, i64, ['+', ['-', ['val->i64', path], 2], 16]],
                [oflags, i64, ['if', ['==', ['arch-id'], 0], 589824, 540672]],
                [fd, i64, -4]
            ],
            [while, ['==', fd, -4], ['set!', fd, [sys, openat, -100, cpath, oflags, 0]]],
            ['if', ['<', fd, 0], [ret, ['fix-word', [shl, fd, 3]]]],
            [
                'let',
                [[rc, i64, -4]],
                [while, ['==', rc, -4], ['set!', rc, [sys, fsync, fd]]],
                ['sys-void', close, fd],
                [ret, ['fix-word', [shl, rc, 3]]]
            ]
        ]
    ].

%% Returns fd-flock routine: flock syscall with portable op mapping, EINTR retry, returns 0 or -errno.
%% Portable ops: 1=LOCK_SH 2=LOCK_EX 4=LOCK_NB 8=LOCK_UN.
xa_air_rt_w1f_fd_flock_routine() ->
    [
        routine,
        "rt_b_fd_flock",
        [[fd_v, val], [op_v, val]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 4],
        [
            'if',
            ['or', ['!=', ['and', ['val->i64', fd_v], 7], 0], ['!=', ['and', ['val->i64', op_v], 7], 0]],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [[fd, i64, [sar, ['val->i64', fd_v], 3]], [op, i64, [sar, ['val->i64', op_v], 3]]],
            ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
            ['if', ['or', ['==', op, 0], ['!=', ['and', op, -16], 0]], [ret, ['fix-word', [shl, -22, 3]]]],
            [
                'let*',
                [[kop, i64, 0]],
                ['if', ['!=', ['and', op, 1], 0], ['set!', kop, ['or', kop, 1]]],
                ['if', ['!=', ['and', op, 2], 0], ['set!', kop, ['or', kop, 2]]],
                ['if', ['!=', ['and', op, 4], 0], ['set!', kop, ['or', kop, 4]]],
                ['if', ['!=', ['and', op, 8], 0], ['set!', kop, ['or', kop, 8]]],
                [
                    'let',
                    [[rc, i64, -4]],
                    [while, ['==', rc, -4], ['set!', rc, [sys, flock, fd, kop]]],
                    [ret, ['fix-word', [shl, rc, 3]]]
                ]
            ]
        ]
    ].

%% Assembles all fd I/O routines into one flat list for the runtime linker.
xa_air_rt_w1f_routines() ->
    [
        xa_air_rt_w1f_open_flags_routine(),
        xa_air_rt_w1f_fd_open_routine(),
        xa_air_rt_w1f_fd_close_routine(),
        xa_air_rt_w1f_fd_size_routine(),
        xa_air_rt_w1f_fd_pread_routine(),
        xa_air_rt_w1f_fd_pwrite_routine(),
        xa_air_rt_w1f_fd_write_append_routine(),
        xa_air_rt_w1f_fd_pread_u8_routine(),
        xa_air_rt_w1f_fd_pwrite_u8_routine(),
        xa_air_rt_w1f_fd_fdatasync_routine(),
        xa_air_rt_w1f_fd_ftruncate_routine(),
        xa_air_rt_w1f_fd_fsync_dir_routine(),
        xa_air_rt_w1f_fd_flock_routine()
    ].

