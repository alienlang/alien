% [Alien pure view (erlang) | 27 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1f_data/0, xa_air_rt_w1f_open_flags_routine/0, xa_air_rt_w1f_fd_open_routine/0, xa_air_rt_w1f_fd_close_routine/0, xa_air_rt_w1f_fd_size_routine/0, xa_air_rt_w1f_fd_pread_routine/0, xa_air_rt_w1f_fd_pwrite_routine/0, xa_air_rt_w1f_fd_write_append_routine/0, xa_air_rt_w1f_fd_pread_u8_routine/0, xa_air_rt_w1f_fd_pwrite_u8_routine/0, xa_air_rt_w1f_fd_fdatasync_routine/0, xa_air_rt_w1f_fd_ftruncate_routine/0, xa_air_rt_w1f_fallocate_routine/0, xa_air_rt_w1f_fd_fallocate_routine/0, xa_air_rt_w1f_fd_fallocate_keep_routine/0, xa_air_rt_w1f_fd_fsync_dir_routine/0, xa_air_rt_w1f_fd_flock_routine/0, xa_air_rt_w1f_crc_steps/2, xa_air_rt_w1f_crc_t0/2, xa_air_rt_w1f_crc_next/3, xa_air_rt_w1f_crc_le_bytes/2, xa_air_rt_w1f_crc_table_bytes/0, xa_air_rt_w1f_crc32c_sw_routine/0, xa_air_rt_w1f_crc32c_raw_routine/0, xa_air_rt_w1f_crc32c_u8_vec_routine/0, xa_air_rt_w1f_crc32c_str_routine/0, xa_air_rt_w1f_routines/0]).

%% Returns static data forms: the fd I/O error message and the 4 KiB CRC32C slicing table.
xa_air_rt_w1f_data() ->
    [
        [data, "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"],
        [data, "rt_d_w1f_crc32c_tab", "raw", xa_air_rt_w1f_crc_table_bytes()]
    ].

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

%% Shared fd-fallocate body: Linux fallocate(fd, mode, off, len) with EINTR retry, returning 0 or -errno (-EBADF for
%% an fd outside 0..2^31-1, -EINVAL for off < 0 or len <= 0, -ENOSYS on the Apple/Windows PAL).
xa_air_rt_w1f_fallocate_routine() ->
    [
        routine,
        "rt_w1f_fallocate",
        [[fd_v, val], [off_v, val], [len_v, val], [mode, i64]],
        '->',
        [val],
        ['call-void', "rt_w1s_chk_cap", 4],
        [
            'if',
            [
                'or',
                ['!=', ['and', ['val->i64', fd_v], 7], 0],
                ['!=', ['and', ['val->i64', off_v], 7], 0],
                ['!=', ['and', ['val->i64', len_v], 7], 0]
            ],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [fd, i64, [sar, ['val->i64', fd_v], 3]],
                [off, i64, [sar, ['val->i64', off_v], 3]],
                [n, i64, [sar, ['val->i64', len_v], 3]],
                [rc, i64, -4]
            ],
            ['if', ['u>', fd, 2147483647], [ret, ['fix-word', [shl, -9, 3]]]],
            ['if', ['or', ['<', off, 0], ['<=', n, 0]], [ret, ['fix-word', [shl, -22, 3]]]],
            [while, ['==', rc, -4], ['set!', rc, [sys, fallocate, fd, mode, off, n]]],
            [ret, ['fix-word', [shl, rc, 3]]]
        ]
    ].

%% Returns fd-fallocate routine: mode 0 reserves the range and zero-extends the file size past it.
xa_air_rt_w1f_fd_fallocate_routine() ->
    [
        routine,
        "rt_b_fd_fallocate",
        [[fd_v, val], [off_v, val], [len_v, val]],
        '->',
        [val],
        [tailcall, "rt_w1f_fallocate", fd_v, off_v, len_v, 0]
    ].

%% Returns fd-fallocate-keep-size routine: FALLOC_FL_KEEP_SIZE (1) reserves blocks without moving EOF.
xa_air_rt_w1f_fd_fallocate_keep_routine() ->
    [
        routine,
        "rt_b_fd_fallocate_keep_size",
        [[fd_v, val], [off_v, val], [len_v, val]],
        '->',
        [val],
        [tailcall, "rt_w1f_fallocate", fd_v, off_v, len_v, 1]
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

%% Fold 8 reflected CRC32C (polynomial 0x82F63B78) shift steps into c, for the build-time slicing table.
xa_air_rt_w1f_crc_steps(C, K) ->
    case (K >= 8) of
        true -> C;
        false ->
            xa_air_rt_w1f_crc_steps(
                case ((C band 1) =:= 1) of
                    true -> ((C bsr 1) bxor 2197175160);
                    false -> (C bsr 1)
                end,
                al_wrap((K + 1))
            )
    end.

%% Build the 256-entry base CRC32C table T0 (byte -> CRC) as a list, accumulating in reverse.
xa_air_rt_w1f_crc_t0(I, Acc) ->
    case (I >= 256) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_w1f_crc_t0(al_wrap((I + 1)), al_cons(xa_air_rt_w1f_crc_steps(I, 0), Acc))
    end.

%% Derive the next slicing table Tk[i] = (Tk-1[i] >> 8) ^ T0[Tk-1[i] & 255] from the previous table list.
xa_air_rt_w1f_crc_next(Prev, T0v, Acc) ->
    case (Prev =:= nil orelse Prev =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Prev),
            xa_air_rt_w1f_crc_next(al_cdr(Prev), T0v, al_cons(((X bsr 8) bxor al_at(T0v, (X band 255))), Acc))
    end.

%% Append the little-endian bytes of each u32 in ws onto acc (reversed), for the raw slicing-table data.
xa_air_rt_w1f_crc_le_bytes(Ws, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false ->
            W = al_car(Ws),
            xa_air_rt_w1f_crc_le_bytes(
                al_cdr(Ws),
                [((W bsr 24) band 255) | [((W bsr 16) band 255) | [((W bsr 8) band 255) | al_cons((W band 255), Acc)]]]
            )
    end.

%% Return the 4 KiB slicing-by-4 CRC32C table (T0..T3, 256 LE u32 each) as a raw byte list for the portable loop.
xa_air_rt_w1f_crc_table_bytes() ->
    T0 = xa_air_rt_w1f_crc_t0(0, nil),
    T0v = al_apply(vec, T0),
    T1 = xa_air_rt_w1f_crc_next(T0, T0v, nil),
    T2 = xa_air_rt_w1f_crc_next(T1, T0v, nil),
    T3 = xa_air_rt_w1f_crc_next(T2, T0v, nil),
    lists:reverse(xa_air_rt_w1f_crc_le_bytes(
    T3,
    xa_air_rt_w1f_crc_le_bytes(T2, xa_air_rt_w1f_crc_le_bytes(T1, xa_air_rt_w1f_crc_le_bytes(T0, nil)))
)).

%% Portable CRC32C over raw bytes, chaining a finished CRC like dbt/crc32c-update: slicing-by-4 over the
%% `rt_d_w1f_crc32c_tab` table, then a byte loop. The fallback on AArch64 and on x86-64 without SSE4.2.
xa_air_rt_w1f_crc32c_sw_routine() ->
    [
        routine,
        "rt_crc32c_sw",
        [[seed, i64], [base, i64], [len, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let*',
            [
                [crc, i64, ['xor', ['and', seed, 4294967295], 4294967295]],
                [tab, i64, ['val->i64', [data, "rt_d_w1f_crc32c_tab"]]],
                [pos, i64, 0]
            ],
            [
                while,
                ['<=', ['+', pos, 4], len],
                [
                    'let',
                    [[x, i64, ['xor', crc, [zext, i64, [load, i32, ['i64->ptr', ['+', base, pos]], 0]]]]],
                    [
                        'set!',
                        crc,
                        [
                            'xor',
                            [
                                'xor',
                                [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 3072]], [shl, ['and', x, 255], 2]]],
                                [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 2048]], [shl, ['and', [shr, x, 8], 255], 2]]]
                            ],
                            [
                                'xor',
                                [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 1024]], [shl, ['and', [shr, x, 16], 255], 2]]],
                                [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', [shr, x, 24], 255], 2]]]
                            ]
                        ]
                    ],
                    ['set!', pos, ['+', pos, 4]]
                ]
            ],
            [
                while,
                ['<', pos, len],
                [
                    'let',
                    [[b, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', base, pos]], 0]]]],
                    [
                        'set!',
                        crc,
                        [
                            'xor',
                            [shr, crc, 8],
                            [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', ['xor', crc, b], 255], 2]]]
                        ]
                    ],
                    ['set!', pos, ['+', pos, 1]]
                ]
            ],
            [ret, ['xor', ['and', crc, 4294967295], 4294967295]]
        ]
    ].

%% CRC32C dispatcher over raw bytes: the SSE4.2 `rt_crc32c_hw` leaf when `rt_has_sse42` is 1, else the portable
%% `rt_crc32c_sw` loop (bit-identical, neither allocates). A flag still 0 (no static-ELF startup probe) is settled
%% first by the leaf's probe mode; the AArch64 stub returns its first argument, 0, so it keeps the portable loop.
xa_air_rt_w1f_crc32c_raw_routine() ->
    [
        routine,
        "rt_crc32c_raw",
        [[seed, i64], [base, i64], [len, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [[f, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sse42"]], 0]]],
            ['if', ['==', f, 0], ['set!', f, [call, "rt_crc32c_hw", 0, 0, -1]]],
            ['if', ['==', f, 1], [tailcall, "rt_crc32c_hw", ['and', seed, 4294967295], base, len]],
            [tailcall, "rt_crc32c_sw", seed, base, len]
        ]
    ].

%% Pure CRC32C builtin for u8-vec: (crc32c-u8-vec seed buf off len) -> i64.
xa_air_rt_w1f_crc32c_u8_vec_routine() ->
    [
        routine,
        "rt_b_crc32c_u8_vec",
        [[seed_v, val], [buf_v, val], [off_v, val], [len_v, val]],
        '->',
        [val],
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
                    ['!=', ['and', ['val->i64', seed_v], 7], 0],
                    ['!=', ['and', ['val->i64', off_v], 7], 0],
                    ['!=', ['and', ['val->i64', len_v], 7], 0]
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
                        [seed, i64, [sar, ['val->i64', seed_v], 3]],
                        [off, i64, [sar, ['val->i64', off_v], 3]],
                        [blen, i64, [sar, ['val->i64', len_v], 3]]
                    ],
                    [
                        'if',
                        ['or', ['<', off, 0], ['<', blen, 0], ['u>', ['+', off, blen], vlen]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[base, i64, ['+', ['-', bw, 5], 16, off]]],
                        ['if', ['==', blen, 0], [ret, ['fix-word', [shl, ['and', seed, 4294967295], 3]]]],
                        ['let', [[crc, i64, [call, "rt_crc32c_raw", seed, base, blen]]], [ret, ['fix-word', [shl, crc, 3]]]]
                    ]
                ]
            ]
        ]
    ].

%% Pure CRC32C builtin for str: (crc32c-str seed s off len) -> i64.
xa_air_rt_w1f_crc32c_str_routine() ->
    [
        routine,
        "rt_b_crc32c_str",
        [[seed_v, val], [s_v, val], [off_v, val], [len_v, val]],
        '->',
        [val],
        [
            'let',
            [[sw, i64, ['val->i64', s_v]]],
            ['if', ['!=', ['and', sw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', ['val->i64', seed_v], 7], 0],
                    ['!=', ['and', ['val->i64', off_v], 7], 0],
                    ['!=', ['and', ['val->i64', len_v], 7], 0]
                ],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [sp, ptr, ['i64->ptr', ['-', sw, 2]]],
                    [slen, i64, [load, i64, sp, 8]],
                    [seed, i64, [sar, ['val->i64', seed_v], 3]],
                    [off, i64, [sar, ['val->i64', off_v], 3]],
                    [blen, i64, [sar, ['val->i64', len_v], 3]]
                ],
                [
                    'if',
                    ['or', ['<', off, 0], ['<', blen, 0], ['u>', ['+', off, blen], slen]],
                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[base, i64, ['+', ['-', sw, 2], 16, off]]],
                    ['if', ['==', blen, 0], [ret, ['fix-word', [shl, ['and', seed, 4294967295], 3]]]],
                    ['let', [[crc, i64, [call, "rt_crc32c_raw", seed, base, blen]]], [ret, ['fix-word', [shl, crc, 3]]]]
                ]
            ]
        ]
    ].

%% Assembles all fd I/O and CRC32C routines into one flat list for the runtime linker.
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
        xa_air_rt_w1f_fd_flock_routine(),
        xa_air_rt_w1f_fallocate_routine(),
        xa_air_rt_w1f_fd_fallocate_routine(),
        xa_air_rt_w1f_fd_fallocate_keep_routine(),
        xa_air_rt_w1f_crc32c_sw_routine(),
        xa_air_rt_w1f_crc32c_raw_routine(),
        xa_air_rt_w1f_crc32c_u8_vec_routine(),
        xa_air_rt_w1f_crc32c_str_routine()
    ].

%% Alien semantics helpers

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

