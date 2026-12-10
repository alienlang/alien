% [Alien pure view (erlang) | 61 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1f_data/0, xa_air_rt_w1f_open_flags_routine/0, xa_air_rt_w1f_fd_open_routine/0, xa_air_rt_w1f_fd_close_routine/0, xa_air_rt_w1f_fd_size_routine/0, xa_air_rt_w1f_fd_pread_routine/0, xa_air_rt_w1f_fd_pwrite_routine/0, xa_air_rt_w1f_fd_write_append_routine/0, xa_air_rt_w1f_fd_pread_u8_routine/0, xa_air_rt_w1f_fd_pwrite_u8_routine/0, xa_air_rt_w1f_fd_fdatasync_routine/0, xa_air_rt_w1f_fd_ftruncate_routine/0, xa_air_rt_w1f_fallocate_routine/0, xa_air_rt_w1f_fd_fallocate_routine/0, xa_air_rt_w1f_fd_fallocate_keep_routine/0, xa_air_rt_w1f_fd_fsync_dir_routine/0, xa_air_rt_w1f_fd_flock_routine/0, xa_air_rt_w1f_crc_steps/2, xa_air_rt_w1f_crc_t0/2, xa_air_rt_w1f_crc_next/3, xa_air_rt_w1f_crc_le_bytes/2, xa_air_rt_w1f_crc_table_bytes/0, xa_air_rt_w1f_crc32c_sw_routine/0, xa_air_rt_w1f_crc32c_raw_routine/0, xa_air_rt_w1f_crc32c_u8_vec_routine/0, xa_air_rt_w1f_crc32c_str_routine/0, xa_air_rt_w1f_crc_ieee_steps/2, xa_air_rt_w1f_crc_ieee_t0/2, xa_air_rt_w1f_crc_ieee_t0_bytes/0, xa_air_rt_w1f_crc_ieee_s8_bytes/0, xa_air_rt_w1f_media_hw_probe_routine/0, xa_air_rt_w1f_crc32_ieee_hw_routine/0, xa_air_rt_w1f_adler32_hw_routine/0, xa_air_rt_w1f_media_hw_flags_routine/0, xa_air_rt_w1f_crc32_ieee_sw_routine/0, xa_air_rt_w1f_crc32_ieee_raw_routine/0, xa_air_rt_w1f_crc32_ieee_u8_vec_routine/0, xa_air_rt_w1f_crc32_ieee_str_routine/0, xa_air_rt_w1f_adler32_sw_routine/0, xa_air_rt_w1f_adler32_raw_routine/0, xa_air_rt_w1f_adler32_update_routine/0, xa_air_rt_w1f_adler32_combine_routine/0, xa_air_rt_w1f_u8_vec_u16_at_routine/0, xa_air_rt_w1f_u8_vec_u32_at_routine/0, xa_air_rt_w1f_u8_vec_u56_at_routine/0, xa_air_rt_w1f_u8_set_word_routine/0, xa_air_rt_w1f_u8_vec_set_u16_routine/0, xa_air_rt_w1f_fbip_u8_vec_set_u16_routine/0, xa_air_rt_w1f_u8_vec_set_u32_routine/0, xa_air_rt_w1f_fbip_u8_vec_set_u32_routine/0, xa_air_rt_w1f_u8_vec_set_u56_routine/0, xa_air_rt_w1f_fbip_u8_vec_set_u56_routine/0, xa_air_rt_w1f_u8_copy_avx_routine/0, xa_air_rt_w1f_u8_copy_routine/0, xa_air_rt_w1f_u8_vec_copy_routine/0, xa_air_rt_w1f_fbip_u8_vec_copy_routine/0, xa_air_rt_w1f_u8_fill_routine/0, xa_air_rt_w1f_u8_vec_fill_routine/0, xa_air_rt_w1f_fbip_u8_vec_fill_routine/0, xa_air_rt_w1f_u8_vec_eq_range_routine/0, xa_air_rt_w1f_routines/0]).

%% Returns static data forms: fd/adler error messages, 4 KiB CRC32C table, 1 KiB wasm32 IEEE CRC-32 table,
%% 8 KiB native slicing-by-8 IEEE CRC-32 table, and the lazy media HW capability flag word.
xa_air_rt_w1f_data() ->
    [
        [data, "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"],
        [
            data,
            "rt_d_w1f_bad_adler_state",
            "string",
            "adler32-*: non-canonical state (expected a, b in 0..65520)"
        ],
        [data, "rt_d_w1f_bad_adler_len", "string", "adler32-combine: len2 must be non-negative"],
        [data, "rt_d_w1f_media_hw_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]],
        [data, "rt_d_w1f_crc32c_tab", "raw", xa_air_rt_w1f_crc_table_bytes()],
        [data, "rt_d_w1f_crc32_ieee_t0", "raw", xa_air_rt_w1f_crc_ieee_t0_bytes()],
        [data, "rt_d_w1f_crc32_ieee_s8", "raw", xa_air_rt_w1f_crc_ieee_s8_bytes()]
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

%% Fold 8 reflected IEEE 802.3 CRC-32 (polynomial 0xEDB88320) shift steps into c, for build-time tables.
xa_air_rt_w1f_crc_ieee_steps(C, K) ->
    case (K >= 8) of
        true -> C;
        false ->
            xa_air_rt_w1f_crc_ieee_steps(
                case ((C band 1) =:= 1) of
                    true -> ((C bsr 1) bxor 3988292384);
                    false -> (C bsr 1)
                end,
                al_wrap((K + 1))
            )
    end.

%% Build the 256-entry base IEEE CRC-32 table T0 (byte -> CRC) as a list, accumulating in reverse.
xa_air_rt_w1f_crc_ieee_t0(I, Acc) ->
    case (I >= 256) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_w1f_crc_ieee_t0(al_wrap((I + 1)), al_cons(xa_air_rt_w1f_crc_ieee_steps(I, 0), Acc))
    end.

%% Return the compact 1 KiB IEEE CRC-32 table T0 (256 LE u32s) for wasm32 so web/WASI bundles stay lean.
xa_air_rt_w1f_crc_ieee_t0_bytes() ->
    lists:reverse(xa_air_rt_w1f_crc_le_bytes(xa_air_rt_w1f_crc_ieee_t0(0, nil), nil)).

%% Return the 8 KiB slicing-by-8 IEEE CRC-32 table (T0..T7, 256 LE u32 each) for the native portable fallback.
xa_air_rt_w1f_crc_ieee_s8_bytes() ->
    T0 = xa_air_rt_w1f_crc_ieee_t0(0, nil),
    T0v = al_apply(vec, T0),
    T1 = xa_air_rt_w1f_crc_next(T0, T0v, nil),
    T2 = xa_air_rt_w1f_crc_next(T1, T0v, nil),
    T3 = xa_air_rt_w1f_crc_next(T2, T0v, nil),
    T4 = xa_air_rt_w1f_crc_next(T3, T0v, nil),
    T5 = xa_air_rt_w1f_crc_next(T4, T0v, nil),
    T6 = xa_air_rt_w1f_crc_next(T5, T0v, nil),
    T7 = xa_air_rt_w1f_crc_next(T6, T0v, nil),
    _Th1 = nil,
    _Th2 = xa_air_rt_w1f_crc_le_bytes(T0, _Th1),
    _Th3 = xa_air_rt_w1f_crc_le_bytes(T1, _Th2),
    _Th4 = xa_air_rt_w1f_crc_le_bytes(T2, _Th3),
    _Th5 = xa_air_rt_w1f_crc_le_bytes(T3, _Th4),
    _Th6 = xa_air_rt_w1f_crc_le_bytes(T4, _Th5),
    _Th7 = xa_air_rt_w1f_crc_le_bytes(T5, _Th6),
    _Th8 = xa_air_rt_w1f_crc_le_bytes(T6, _Th7),
    _Th9 = xa_air_rt_w1f_crc_le_bytes(T7, _Th8),
    lists:reverse(_Th9).

%% Hardware leaf stubs for IEEE CRC-32 and Adler-32: replaced by hand-assembled PCLMULQDQ / AVX2 / SSSE3 leaves on
%% x86-64 SysV (`x64-hw-leaf`) and PMULL / NEON leaves on AArch64 (`a64-media-hw`); portable stubs elsewhere.
xa_air_rt_w1f_media_hw_probe_routine() ->
    [
        routine,
        "rt_media_hw_probe",
        [[envp, i64]],
        '->',
        [i64],
        [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
        [ret, 1]
    ].

%% Hardware IEEE CRC-32 leaf stub (len >= 64, len % 16 == 0): PCLMULQDQ on x86-64 SysV, PMULL on AArch64.
xa_air_rt_w1f_crc32_ieee_hw_routine() ->
    [
        routine,
        "rt_crc32_ieee_hw",
        [[seed, i64], [base, i64], [len, i64]],
        '->',
        [i64],
        [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
        [ret, 0]
    ].

%% Hardware Adler-32 leaf stub (len % 32 == 0 for AVX2 mode 2; len % 16 == 0 for SSSE3/NEON mode 1).
xa_air_rt_w1f_adler32_hw_routine() ->
    [
        routine,
        "rt_adler32_hw",
        [[state, i64], [base, i64], [len, i64], [mode, i64]],
        '->',
        [i64],
        [attrs, noguard, noinline, 'x64-hw-leaf', 'a64-media-hw'],
        [ret, 0]
    ].

%% Lazy cached media checksum hardware feature flags: bit 0 = probed, bit 1 = PCLMULQDQ/PMULL IEEE CRC-32,
%% bit 2 = AVX2/NEON Adler-32, bit 3 = SSSE3 Adler-32. Honors ALIEN_NO_HW_MEDIA=1.
xa_air_rt_w1f_media_hw_flags_routine() ->
    [
        routine,
        "rt_w1f_media_hw_flags",
        nil,
        '->',
        [i64],
        [attrs, noguard],
        [
            impl,
            [wasm32, [ret, 1]],
            [windows, [ret, 1]],
            [apple, [ret, ['if', ['==', ['arch-id'], 1], 7, 1]]],
            [
                portable,
                [
                    'let*',
                    [
                        [p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_w1f_media_hw_flags"]]]],
                        [f, i64, [load, i64, p, 0]]
                    ],
                    ['if', ['!=', f, 0], [ret, f]],
                    [
                        'let',
                        [[v, i64, [call, "rt_media_hw_probe", [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]]]],
                        [store, i64, p, 0, v],
                        [ret, v]
                    ]
                ]
            ]
        ]
    ].

%% Portable IEEE 802.3 CRC-32 over raw bytes: compact 1 KiB T0 table on wasm32 (4-byte unrolled Sarwate loop),
%% 8 KiB slicing-by-8 table on native targets, followed by a byte tail loop.
xa_air_rt_w1f_crc32_ieee_sw_routine() ->
    [
        routine,
        "rt_crc32_ieee_sw",
        [[seed, i64], [base, i64], [len, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            impl,
            [
                wasm32,
                [
                    'let*',
                    [
                        [crc, i64, ['xor', ['and', seed, 4294967295], 4294967295]],
                        [tab, i64, ['val->i64', [data, "rt_d_w1f_crc32_ieee_t0"]]],
                        [p, i64, base],
                        ['end', i64, ['+', base, len]],
                        [lim4, i64, ['-', 'end', 3]]
                    ],
                    [
                        while,
                        ['<', p, lim4],
                        ['set!', crc, ['xor', crc, [zext, i64, [load, i32, ['i64->ptr', p], 0]]]],
                        [
                            'set!',
                            crc,
                            ['xor', [shr, crc, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', crc, 255], 2]]]]
                        ],
                        [
                            'set!',
                            crc,
                            ['xor', [shr, crc, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', crc, 255], 2]]]]
                        ],
                        [
                            'set!',
                            crc,
                            ['xor', [shr, crc, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', crc, 255], 2]]]]
                        ],
                        [
                            'set!',
                            crc,
                            ['xor', [shr, crc, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', crc, 255], 2]]]]
                        ],
                        ['set!', p, ['+', p, 4]]
                    ],
                    [
                        while,
                        ['<', p, 'end'],
                        [
                            'let',
                            [[b, i64, [zext, i64, [load, i8, ['i64->ptr', p], 0]]]],
                            [
                                'set!',
                                crc,
                                [
                                    'xor',
                                    [shr, crc, 8],
                                    [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', ['xor', crc, b], 255], 2]]]
                                ]
                            ],
                            ['set!', p, ['+', p, 1]]
                        ]
                    ],
                    [ret, ['xor', ['and', crc, 4294967295], 4294967295]]
                ]
            ],
            [
                portable,
                [
                    'let*',
                    [
                        [crc, i64, ['xor', ['and', seed, 4294967295], 4294967295]],
                        [tbase, i64, ['val->i64', [data, "rt_d_w1f_crc32_ieee_s8"]]],
                        [p, i64, base],
                        ['end', i64, ['+', base, len]],
                        [lim8, i64, ['-', 'end', 7]]
                    ],
                    [
                        while,
                        ['<', p, lim8],
                        [
                            'let*',
                            [
                                [w, i64, [load, i64, ['i64->ptr', p], 0]],
                                [lo, i64, ['xor', crc, ['and', w, 4294967295]]],
                                [hi, i64, [shr, w, 32]],
                                [c7, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', lo, 255], 2]]], 7168]]],
                                [
                                    c6,
                                    i64,
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', [shr, lo, 8], 255], 2]]], 6144]]
                                ],
                                [
                                    c5,
                                    i64,
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', [shr, lo, 16], 255], 2]]], 5120]]
                                ],
                                [
                                    c4,
                                    i64,
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', [shr, lo, 24], 255], 2]]], 4096]]
                                ],
                                [c3, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', hi, 255], 2]]], 3072]]],
                                [
                                    c2,
                                    i64,
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', [shr, hi, 8], 255], 2]]], 2048]]
                                ],
                                [
                                    c1,
                                    i64,
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', [shr, hi, 16], 255], 2]]], 1024]]
                                ],
                                [
                                    c0,
                                    i64,
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', [shr, hi, 24], 255], 2]]], 0]]
                                ]
                            ],
                            [
                                'set!',
                                crc,
                                ['xor', ['xor', ['xor', c7, c6], ['xor', c5, c4]], ['xor', ['xor', c3, c2], ['xor', c1, c0]]]
                            ],
                            ['set!', p, ['+', p, 8]]
                        ]
                    ],
                    [
                        while,
                        ['<', p, 'end'],
                        [
                            'let',
                            [[b, i64, [zext, i64, [load, i8, ['i64->ptr', p], 0]]]],
                            [
                                'set!',
                                crc,
                                [
                                    'xor',
                                    [shr, crc, 8],
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tbase, [shl, ['and', ['xor', crc, b], 255], 2]]], 0]]
                                ]
                            ],
                            ['set!', p, ['+', p, 1]]
                        ]
                    ],
                    [ret, ['xor', ['and', crc, 4294967295], 4294967295]]
                ]
            ]
        ]
    ].

%% IEEE CRC-32 dispatcher over raw bytes: hardware PCLMULQDQ / PMULL leaf for >= 64 B spans (processing a
%% multiple of 16 bytes) plus portable tail, or portable slicing-by-8 / wasm32 table directly.
xa_air_rt_w1f_crc32_ieee_raw_routine() ->
    [
        routine,
        "rt_crc32_ieee_raw",
        [[seed, i64], [base, i64], [len, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            impl,
            [wasm32, [tailcall, "rt_crc32_ieee_sw", seed, base, len]],
            [windows, [tailcall, "rt_crc32_ieee_sw", seed, base, len]],
            [
                portable,
                ['if', ['<', len, 64], [tailcall, "rt_crc32_ieee_sw", seed, base, len]],
                [
                    'let',
                    [[f, i64, [call, "rt_w1f_media_hw_flags"]]],
                    [
                        'if',
                        ['!=', ['and', f, 2], 0],
                        [
                            'let*',
                            [
                                [n16, i64, ['and', len, -16]],
                                [crc, i64, [call, "rt_crc32_ieee_hw", ['and', seed, 4294967295], base, n16]],
                                ['rem', i64, ['-', len, n16]]
                            ],
                            ['if', ['==', 'rem', 0], [ret, crc]],
                            [tailcall, "rt_crc32_ieee_sw", crc, ['+', base, n16], 'rem']
                        ]
                    ],
                    [tailcall, "rt_crc32_ieee_sw", seed, base, len]
                ]
            ]
        ]
    ].

%% Pure IEEE 802.3 CRC-32 builtin for u8-vec: (crc32-ieee-u8-vec seed buf off len) -> i64.
xa_air_rt_w1f_crc32_ieee_u8_vec_routine() ->
    [
        routine,
        "rt_b_crc32_ieee_u8_vec",
        [[seed_v, val], [buf_v, val], [off_v, val], [len_v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[bw, i64, ['val->i64', buf_v]]],
            [
                'if',
                ['!=', ['and', bw, 7], 5],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_u8v"]], [ret, [nil]]]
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
                    ['if', ['==', blen, 0], [ret, ['fix-word', [shl, ['and', seed, 4294967295], 3]]]],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, blen, 6]]]],
                    [
                        'let*',
                        [
                            [base, i64, ['+', ['-', ['val->i64', buf_v], 5], 16, off]],
                            [crc, i64, [call, "rt_crc32_ieee_raw", seed, base, blen]]
                        ],
                        [ret, ['fix-word', [shl, crc, 3]]]
                    ]
                ]
            ]
        ]
    ].

%% Pure IEEE 802.3 CRC-32 builtin for str: (crc32-ieee-str seed s off len) -> i64.
xa_air_rt_w1f_crc32_ieee_str_routine() ->
    [
        routine,
        "rt_b_crc32_ieee_str",
        [[seed_v, val], [s_v, val], [off_v, val], [len_v, val]],
        '->',
        [val],
        [attrs, noguard],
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
                ['if', ['==', blen, 0], [ret, ['fix-word', [shl, ['and', seed, 4294967295], 3]]]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, blen, 6]]]],
                [
                    'let*',
                    [
                        [base, i64, ['+', ['-', ['val->i64', s_v], 2], 16, off]],
                        [crc, i64, [call, "rt_crc32_ieee_raw", seed, base, blen]]
                    ],
                    [ret, ['fix-word', [shl, crc, 3]]]
                ]
            ]
        ]
    ].

%% Portable RFC 1950 Adler-32 over raw bytes with NMAX=5552 deferred modulo and 16-byte unrolled inner loop.
xa_air_rt_w1f_adler32_sw_routine() ->
    [
        routine,
        "rt_adler32_sw",
        [[state, i64], [base, i64], [len, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            'let',
            [[a, i64, ['and', state, 65535]], [b, i64, [shr, state, 16]], [p, i64, base], ['rem', i64, len]],
            [
                while,
                ['>', 'rem', 0],
                [
                    'let',
                    [[k, i64, ['if', ['<', 'rem', 5552], 'rem', 5552]]],
                    ['set!', 'rem', ['-', 'rem', k]],
                    [
                        while,
                        ['>=', k, 16],
                        [
                            'let',
                            [[q, ptr, ['i64->ptr', p]]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 0]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 1]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 2]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 3]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 4]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 5]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 6]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 7]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 8]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 9]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 10]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 11]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 12]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 13]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 14]]]],
                            ['set!', b, ['+', b, a]],
                            ['set!', a, ['+', a, [zext, i64, [load, i8, q, 15]]]],
                            ['set!', b, ['+', b, a]]
                        ],
                        ['set!', p, ['+', p, 16]],
                        ['set!', k, ['-', k, 16]]
                    ],
                    [
                        while,
                        ['>', k, 0],
                        ['set!', a, ['+', a, [zext, i64, [load, i8, ['i64->ptr', p], 0]]]],
                        ['set!', b, ['+', b, a]],
                        ['set!', p, ['+', p, 1]],
                        ['set!', k, ['-', k, 1]]
                    ],
                    ['set!', a, [urem, a, 65521]],
                    ['set!', b, [urem, b, 65521]]
                ]
            ],
            [ret, ['or', [shl, b, 16], a]]
        ]
    ].

%% Adler-32 dispatcher over raw bytes: AVX2 32B/iter or SSSE3 16B/iter on x86-64 SysV, NEON 16B/iter on AArch64,
%% and portable 16-unrolled NMAX=5552 loop for tails and other targets.
xa_air_rt_w1f_adler32_raw_routine() ->
    [
        routine,
        "rt_adler32_raw",
        [[state, i64], [base, i64], [len, i64]],
        '->',
        [i64],
        [attrs, noguard],
        [
            impl,
            [wasm32, [tailcall, "rt_adler32_sw", state, base, len]],
            [windows, [tailcall, "rt_adler32_sw", state, base, len]],
            [
                aarch64,
                ['if', ['<', len, 16], [tailcall, "rt_adler32_sw", state, base, len]],
                [
                    'let',
                    [[f, i64, [call, "rt_w1f_media_hw_flags"]]],
                    [
                        'if',
                        ['!=', ['and', f, 4], 0],
                        [
                            'let*',
                            [
                                [n16, i64, ['and', len, -16]],
                                [st, i64, [call, "rt_adler32_hw", state, base, n16, 1]],
                                ['rem', i64, ['-', len, n16]]
                            ],
                            ['if', ['==', 'rem', 0], [ret, st]],
                            [tailcall, "rt_adler32_sw", st, ['+', base, n16], 'rem']
                        ]
                    ],
                    [tailcall, "rt_adler32_sw", state, base, len]
                ]
            ],
            [
                portable,
                ['if', ['<', len, 16], [tailcall, "rt_adler32_sw", state, base, len]],
                [
                    'let',
                    [[f, i64, [call, "rt_w1f_media_hw_flags"]]],
                    [
                        'if',
                        ['and', ['!=', ['and', f, 4], 0], ['>=', len, 32]],
                        [
                            'let*',
                            [
                                [n32, i64, ['and', len, -32]],
                                [st, i64, [call, "rt_adler32_hw", state, base, n32, 2]],
                                ['rem', i64, ['-', len, n32]]
                            ],
                            ['if', ['==', 'rem', 0], [ret, st]],
                            [tailcall, "rt_adler32_sw", st, ['+', base, n32], 'rem']
                        ]
                    ],
                    [
                        'if',
                        ['!=', ['and', f, 8], 0],
                        [
                            'let*',
                            [
                                [n16, i64, ['and', len, -16]],
                                [st, i64, [call, "rt_adler32_hw", state, base, n16, 1]],
                                ['rem', i64, ['-', len, n16]]
                            ],
                            ['if', ['==', 'rem', 0], [ret, st]],
                            [tailcall, "rt_adler32_sw", st, ['+', base, n16], 'rem']
                        ]
                    ],
                    [tailcall, "rt_adler32_sw", state, base, len]
                ]
            ]
        ]
    ].

%% Pure RFC 1950 Adler-32 update builtin for str and u8-vec slices: (adler32-update adler s off len) -> i64.
%% Validates canonical state (a, b in 0..65520, no stray high bits) and bounds even when len == 0.
xa_air_rt_w1f_adler32_update_routine() ->
    [
        routine,
        "rt_b_adler32_update",
        [[adler_v, val], [s_v, val], [off_v, val], [len_v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[sw, i64, ['val->i64', s_v]], [tg, i64, ['and', sw, 7]], [slen, i64, 0], [poff, i64, 14]],
            [
                'if',
                ['==', tg, 2],
                ['set!', slen, [load, i64, ['i64->ptr', ['-', sw, 2]], 8]],
                [
                    'if',
                    ['and', ['==', tg, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', sw, 5]], 0], 248], 248]],
                    [progn, ['set!', slen, [load, i64, ['i64->ptr', ['-', sw, 5]], 8]], ['set!', poff, 11]],
                    [progn, ['call-void', "rt_err_type"], [ret, [nil]]]
                ]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', ['val->i64', adler_v], 7], 0],
                    ['!=', ['and', ['val->i64', off_v], 7], 0],
                    ['!=', ['and', ['val->i64', len_v], 7], 0]
                ],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [state, i64, [sar, ['val->i64', adler_v], 3]],
                    [off, i64, [sar, ['val->i64', off_v], 3]],
                    [blen, i64, [sar, ['val->i64', len_v], 3]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['u>', state, 4294967295],
                        ['>=', ['and', state, 65535], 65521],
                        ['>=', [shr, state, 16], 65521]
                    ],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_adler_state"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['<', off, 0], ['<', blen, 0], ['u>', ['+', off, blen], slen]],
                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                ],
                ['if', ['==', blen, 0], [ret, adler_v]],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, blen, 6]]]],
                [
                    'let*',
                    [
                        [base, i64, ['+', ['+', ['val->i64', s_v], poff], off]],
                        [res, i64, [call, "rt_adler32_raw", state, base, blen]]
                    ],
                    [ret, ['fix-word', [shl, res, 3]]]
                ]
            ]
        ]
    ].

%% Pure RFC 1950 Adler-32 combine builtin: (adler32-combine adler1 adler2 len2) -> i64.
%% Requires canonical adler1/adler2 (a, b in 0..65520) and non-negative fixnum len2 (no 0xffffffff sentinel).
xa_air_rt_w1f_adler32_combine_routine() ->
    [
        routine,
        "rt_b_adler32_combine",
        [[a1_v, val], [a2_v, val], [len2_v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'if',
            [
                'or',
                ['!=', ['and', ['val->i64', a1_v], 7], 0],
                ['!=', ['and', ['val->i64', a2_v], 7], 0],
                ['!=', ['and', ['val->i64', len2_v], 7], 0]
            ],
            [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
        ],
        [
            'let*',
            [
                [s1, i64, [sar, ['val->i64', a1_v], 3]],
                [s2, i64, [sar, ['val->i64', a2_v], 3]],
                [len2, i64, [sar, ['val->i64', len2_v], 3]]
            ],
            [
                'if',
                [
                    'or',
                    ['u>', s1, 4294967295],
                    ['>=', ['and', s1, 65535], 65521],
                    ['>=', [shr, s1, 16], 65521],
                    ['u>', s2, 4294967295],
                    ['>=', ['and', s2, 65535], 65521],
                    ['>=', [shr, s2, 16], 65521]
                ],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_adler_state"]], [ret, [nil]]]
            ],
            [
                'if',
                ['<', len2, 0],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1f_bad_adler_len"]], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    ['rem', i64, [urem, len2, 65521]],
                    [a1, i64, ['and', s1, 65535]],
                    [sum2, i64, [urem, ['*', 'rem', a1], 65521]],
                    [sum1, i64, ['+', ['+', a1, ['and', s2, 65535]], 65520]]
                ],
                ['set!', sum2, ['-', ['+', ['+', ['+', sum2, [shr, s1, 16]], [shr, s2, 16]], 65521], 'rem']],
                ['if', ['>=', sum1, 131042], ['set!', sum1, ['-', sum1, 131042]]],
                ['if', ['>=', sum1, 65521], ['set!', sum1, ['-', sum1, 65521]]],
                ['if', ['>=', sum2, 131042], ['set!', sum2, ['-', sum2, 131042]]],
                ['if', ['>=', sum2, 65521], ['set!', sum2, ['-', sum2, 65521]]],
                [ret, ['fix-word', [shl, ['or', [shl, sum2, 16], sum1], 3]]]
            ]
        ]
    ].

%% Pure little-endian unsigned 16-bit load from a u8-vec: (u8-vec-u16-at v off) -> i64.
xa_air_rt_w1f_u8_vec_u16_at_routine() ->
    [
        routine,
        "rt_b_u8_vec_u16_at",
        [[v, val], [off, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", w]],
            [
                'if',
                ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 248],
                [tailcall, "rt_w1d_err_not_u8v_val", w]
            ],
            [
                'let',
                [[wo, i64, ['val->i64', off]]],
                ['if', ['!=', ['and', wo, 7], 0], [tailcall, "rt_prim_oob_val"]],
                [
                    'let',
                    [[o, i64, [sar, wo, 3]], [n, i64, [load, i64, ['i64->ptr', w], 3]]],
                    ['if', ['or', ['u>', o, n], ['u>', 2, ['-', n, o]]], [tailcall, "rt_prim_oob_val"]],
                    [ret, ['fix-word', [shl, [zext, i64, [load, i16, ['i64->ptr', ['+', w, o]], 11]], 3]]]
                ]
            ]
        ]
    ].

%% Pure little-endian unsigned 32-bit load from a u8-vec: (u8-vec-u32-at v off) -> i64.
xa_air_rt_w1f_u8_vec_u32_at_routine() ->
    [
        routine,
        "rt_b_u8_vec_u32_at",
        [[v, val], [off, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", w]],
            [
                'if',
                ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 248],
                [tailcall, "rt_w1d_err_not_u8v_val", w]
            ],
            [
                'let',
                [[wo, i64, ['val->i64', off]]],
                ['if', ['!=', ['and', wo, 7], 0], [tailcall, "rt_prim_oob_val"]],
                [
                    'let',
                    [[o, i64, [sar, wo, 3]], [n, i64, [load, i64, ['i64->ptr', w], 3]]],
                    ['if', ['or', ['u>', o, n], ['u>', 4, ['-', n, o]]], [tailcall, "rt_prim_oob_val"]],
                    [ret, ['fix-word', [shl, [zext, i64, [load, i32, ['i64->ptr', ['+', w, o]], 11]], 3]]]
                ]
            ]
        ]
    ].

%% Pure little-endian unsigned 56-bit load from a u8-vec: exact 4+2+1 composition so byte off+7 is never read.
xa_air_rt_w1f_u8_vec_u56_at_routine() ->
    [
        routine,
        "rt_b_u8_vec_u56_at",
        [[v, val], [off, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", w]],
            [
                'if',
                ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 248],
                [tailcall, "rt_w1d_err_not_u8v_val", w]
            ],
            [
                'let',
                [[wo, i64, ['val->i64', off]]],
                ['if', ['!=', ['and', wo, 7], 0], [tailcall, "rt_prim_oob_val"]],
                [
                    'let',
                    [[o, i64, [sar, wo, 3]], [n, i64, [load, i64, ['i64->ptr', w], 3]]],
                    ['if', ['or', ['u>', o, n], ['u>', 7, ['-', n, o]]], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let*',
                        [
                            [p, ptr, ['i64->ptr', ['+', w, o]]],
                            [lo, i64, [zext, i64, [load, i32, p, 11]]],
                            [mid, i64, [zext, i64, [load, i16, p, 15]]],
                            [hi, i64, [zext, i64, [load, i8, p, 17]]]
                        ],
                        [ret, ['fix-word', [shl, ['or', ['or', lo, [shl, mid, 32]], [shl, hi, 48]], 3]]]
                    ]
                ]
            ]
        ]
    ].

%% Checked little-endian word store (width 2, 4, or 7) into a u8-vec; validates receiver, bounds, and fixnum val
%% before any copy or write. Width 7 uses exact 4+2+1 stores so byte off+7 is never touched.
xa_air_rt_w1f_u8_set_word_routine() ->
    [
        routine,
        "rt_w1f_u8_set_word",
        [[v, val], [off, val], [val_v, val], [width, i64], [affine, i64]],
        '->',
        [val],
        [
            'let',
            [[w, i64, ['val->i64', v]]],
            ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", w]],
            [
                'if',
                ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 248],
                [tailcall, "rt_w1d_err_not_u8v_val", w]
            ],
            [
                'let',
                [[wo, i64, ['val->i64', off]]],
                ['if', ['!=', ['and', wo, 7], 0], [tailcall, "rt_prim_oob_val"]],
                [
                    'let',
                    [[o, i64, [sar, wo, 3]], [n, i64, [load, i64, ['i64->ptr', w], 3]]],
                    ['if', ['or', ['u>', o, n], ['u>', width, ['-', n, o]]], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let',
                        [[wv, i64, ['val->i64', val_v]]],
                        ['if', ['!=', ['and', wv, 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                        [
                            'let',
                            [[raw, i64, [sar, wv, 3]], [sb, i64, ['tc-load', sandbox]], [obj, i64, 0]],
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', affine, 0],
                                    ['!=', sb, 2],
                                    ['==', [call, "rt_w1d_vec_writable", ['-', ['val->i64', v], 5]], 1]
                                ],
                                ['set!', obj, ['-', ['val->i64', v], 5]],
                                [
                                    'let',
                                    [[total, i64, ['and', ['+', n, 23], -8]]],
                                    ['if', ['==', sb, 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, total, 6]]]],
                                    ['set!', obj, [call, "rt_alloc", total]],
                                    [
                                        'let',
                                        [[src, i64, ['-', ['val->i64', v], 5]]],
                                        [memcpy, ['i64->ptr', ['+', obj, 8]], ['i64->ptr', ['+', src, 8]], ['-', total, 8]],
                                        [store, i64, ['i64->ptr', obj], 0, ['and', [load, i64, ['i64->ptr', src], 0], -5]]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[dp, ptr, ['i64->ptr', ['+', ['+', obj, 16], o]]]],
                                [
                                    'if',
                                    ['==', width, 2],
                                    [store, i16, dp, 0, [trunc, i16, raw]],
                                    [
                                        'if',
                                        ['==', width, 4],
                                        [store, i32, dp, 0, [trunc, i32, raw]],
                                        [
                                            progn,
                                            [store, i32, dp, 0, [trunc, i32, raw]],
                                            [store, i16, dp, 4, [trunc, i16, [shr, raw, 32]]],
                                            [store, i8, dp, 6, [trunc, i8, [shr, raw, 48]]]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, ['i64->val', ['or', obj, 5]]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Shared copy-first entry for (u8-vec-set-u16 v off val).
xa_air_rt_w1f_u8_vec_set_u16_routine() ->
    [
        routine,
        "rt_b_u8_vec_set_u16",
        [[v, val], [off, val], [x, val]],
        '->',
        [val],
        [attrs, noguard],
        [tailcall, "rt_w1f_u8_set_word", v, off, x, 2, 0]
    ].

%% Affine in-place FBIP entry for (u8-vec-set-u16 v off val).
xa_air_rt_w1f_fbip_u8_vec_set_u16_routine() ->
    [
        routine,
        "rt_fbip_u8_vec_set_u16",
        [[v, val], [off, val], [x, val]],
        '->',
        [val],
        [attrs, noguard],
        [tailcall, "rt_w1f_u8_set_word", v, off, x, 2, 1]
    ].

%% Shared copy-first entry for (u8-vec-set-u32 v off val).
xa_air_rt_w1f_u8_vec_set_u32_routine() ->
    [
        routine,
        "rt_b_u8_vec_set_u32",
        [[v, val], [off, val], [x, val]],
        '->',
        [val],
        [attrs, noguard],
        [tailcall, "rt_w1f_u8_set_word", v, off, x, 4, 0]
    ].

%% Affine in-place FBIP entry for (u8-vec-set-u32 v off val).
xa_air_rt_w1f_fbip_u8_vec_set_u32_routine() ->
    [
        routine,
        "rt_fbip_u8_vec_set_u32",
        [[v, val], [off, val], [x, val]],
        '->',
        [val],
        [attrs, noguard],
        [tailcall, "rt_w1f_u8_set_word", v, off, x, 4, 1]
    ].

%% Shared copy-first entry for (u8-vec-set-u56 v off val).
xa_air_rt_w1f_u8_vec_set_u56_routine() ->
    [
        routine,
        "rt_b_u8_vec_set_u56",
        [[v, val], [off, val], [x, val]],
        '->',
        [val],
        [attrs, noguard],
        [tailcall, "rt_w1f_u8_set_word", v, off, x, 7, 0]
    ].

%% Affine in-place FBIP entry for (u8-vec-set-u56 v off val).
xa_air_rt_w1f_fbip_u8_vec_set_u56_routine() ->
    [
        routine,
        "rt_fbip_u8_vec_set_u56",
        [[v, val], [off, val], [x, val]],
        '->',
        [val],
        [attrs, noguard],
        [tailcall, "rt_w1f_u8_set_word", v, off, x, 7, 1]
    ].

%% Fast 128-byte-unrolled AVX2 non-overlapping byte copy for `u8-vec-copy` when `cnt >= 128` on AVX2 x86-64 hosts.
xa_air_rt_w1f_u8_copy_avx_routine() ->
    [
        routine,
        "rt_w1f_u8_copy_avx",
        [[d, i64], [s, i64], [n, i64]],
        '->',
        nil,
        [attrs, noguard, noinline],
        [
            impl,
            [
                'x86-64',
                [
                    'let',
                    [[dp, ptr, ['i64->ptr', d]], [sp, ptr, ['i64->ptr', s]], ['rem', i64, n]],
                    [
                        while,
                        ['u>=', 'rem', 128],
                        [
                            'let',
                            [
                                [v0, [vec, i32, 8], [vload, [vec, i32, 8], sp, 0]],
                                [v1, [vec, i32, 8], [vload, [vec, i32, 8], sp, 32]],
                                [v2, [vec, i32, 8], [vload, [vec, i32, 8], sp, 64]],
                                [v3, [vec, i32, 8], [vload, [vec, i32, 8], sp, 96]]
                            ],
                            [vstore, [vec, i32, 8], dp, 0, v0],
                            [vstore, [vec, i32, 8], dp, 32, v1],
                            [vstore, [vec, i32, 8], dp, 64, v2],
                            [vstore, [vec, i32, 8], dp, 96, v3]
                        ],
                        ['set!', dp, ['ptr+', dp, 128]],
                        ['set!', sp, ['ptr+', sp, 128]],
                        ['set!', 'rem', ['-', 'rem', 128]]
                    ],
                    [vzeroupper],
                    ['if', ['>', 'rem', 0], [memcpy, dp, sp, 'rem']]
                ]
            ],
            [portable, [memcpy, ['i64->ptr', d], ['i64->ptr', s], n]]
        ]
    ].

%% Checked overlap-safe memmove copy between u8-vecs: (u8-vec-copy dst dst-off src src-off count) -> u8-vec.
%% Empty span or self-identity offset returns dst; affine writable dst updates in place via rt_w1d_u8_move/memcpy.
xa_air_rt_w1f_u8_copy_routine() ->
    [
        routine,
        "rt_w1f_u8_copy",
        [[dst, val], [doff_v, val], [src, val], [soff_v, val], [cnt_v, val], [affine, i64]],
        '->',
        [val],
        [
            'let',
            [[dw, i64, ['val->i64', dst]], [sw, i64, ['val->i64', src]]],
            ['if', ['!=', ['and', dw, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", dw]],
            [
                'if',
                ['!=', ['and', [load, i64, ['i64->ptr', dw], -5], 248], 248],
                [tailcall, "rt_w1d_err_not_u8v_val", dw]
            ],
            ['if', ['!=', ['and', sw, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", sw]],
            [
                'if',
                ['!=', ['and', [load, i64, ['i64->ptr', sw], -5], 248], 248],
                [tailcall, "rt_w1d_err_not_u8v_val", sw]
            ],
            [
                'if',
                [
                    '!=',
                    ['and', ['or', ['val->i64', doff_v], ['or', ['val->i64', soff_v], ['val->i64', cnt_v]]], 7],
                    0
                ],
                [tailcall, "rt_prim_oob_val"]
            ],
            [
                'let',
                [
                    [doff, i64, [sar, ['val->i64', doff_v], 3]],
                    [soff, i64, [sar, ['val->i64', soff_v], 3]],
                    [cnt, i64, [sar, ['val->i64', cnt_v], 3]],
                    [dlen, i64, [load, i64, ['i64->ptr', dw], 3]],
                    [slen, i64, [load, i64, ['i64->ptr', sw], 3]],
                    [sb, i64, ['tc-load', sandbox]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['u>', doff, dlen],
                        ['u>', soff, slen],
                        ['u>', cnt, ['-', dlen, doff]],
                        ['u>', cnt, ['-', slen, soff]]
                    ],
                    [tailcall, "rt_prim_oob_val"]
                ],
                ['if', ['==', cnt, 0], [ret, dst]],
                ['if', ['and', ['==', dw, sw], ['==', doff, soff]], [ret, dst]],
                [
                    'if',
                    [
                        'and',
                        ['!=', affine, 0],
                        ['!=', sb, 2],
                        ['==', [call, "rt_w1d_vec_writable", ['-', ['val->i64', dst], 5]], 1]
                    ],
                    [
                        'let',
                        [
                            [dp, i64, ['+', ['+', ['val->i64', dst], 11], doff]],
                            [sp, i64, ['+', ['+', ['val->i64', src], 11], soff]]
                        ],
                        [
                            'if',
                            ['==', ['val->i64', dst], ['val->i64', src]],
                            ['call-void', "rt_w1d_u8_move", dp, sp, cnt],
                            [
                                'if',
                                ['and', ['u>=', cnt, 128], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]],
                                ['call-void', "rt_w1f_u8_copy_avx", dp, sp, cnt],
                                [memcpy, ['i64->ptr', dp], ['i64->ptr', sp], cnt]
                            ]
                        ],
                        [ret, dst]
                    ]
                ],
                [
                    'let',
                    [[total, i64, ['and', ['+', dlen, 23], -8]]],
                    [
                        'if',
                        ['==', sb, 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, ['+', [shr, total, 6], [shr, cnt, 6]]]]
                    ],
                    [
                        'let*',
                        [[obj, i64, [call, "rt_alloc", total]], [dsrc, i64, ['-', ['val->i64', dst], 5]]],
                        [memcpy, ['i64->ptr', ['+', obj, 8]], ['i64->ptr', ['+', dsrc, 8]], ['-', total, 8]],
                        [store, i64, ['i64->ptr', obj], 0, ['and', [load, i64, ['i64->ptr', dsrc], 0], -5]],
                        [
                            memcpy,
                            ['i64->ptr', ['+', ['+', obj, 16], doff]],
                            ['i64->ptr', ['+', ['+', ['val->i64', src], 11], soff]],
                            cnt
                        ],
                        [ret, ['i64->val', ['or', obj, 5]]]
                    ]
                ]
            ]
        ]
    ].

%% Shared copy-first entry for (u8-vec-copy dst dst-off src src-off count).
xa_air_rt_w1f_u8_vec_copy_routine() ->
    [
        routine,
        "rt_b_u8_vec_copy",
        [[dst, val], [doff, val], [src, val], [soff, val], [cnt, val]],
        '->',
        [val],
        [attrs, noguard],
        [tailcall, "rt_w1f_u8_copy", dst, doff, src, soff, cnt, 0]
    ].

%% Affine in-place FBIP entry for (u8-vec-copy dst dst-off src src-off count).
xa_air_rt_w1f_fbip_u8_vec_copy_routine() ->
    [
        routine,
        "rt_fbip_u8_vec_copy",
        [[dst, val], [doff, val], [src, val], [soff, val], [cnt, val]],
        '->',
        [val],
        [attrs, noguard],
        [tailcall, "rt_w1f_u8_copy", dst, doff, src, soff, cnt, 1]
    ].

%% Checked byte-span fill on a u8-vec: (u8-vec-fill dst off count byte) -> u8-vec.
%% Validates receiver, bounds, and fixnum byte before empty-span return, copy, or memset.
xa_air_rt_w1f_u8_fill_routine() ->
    [
        routine,
        "rt_w1f_u8_fill",
        [[dst, val], [off_v, val], [cnt_v, val], [byte_v, val], [affine, i64]],
        '->',
        [val],
        [
            'let',
            [[dw, i64, ['val->i64', dst]]],
            ['if', ['!=', ['and', dw, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", dw]],
            [
                'if',
                ['!=', ['and', [load, i64, ['i64->ptr', dw], -5], 248], 248],
                [tailcall, "rt_w1d_err_not_u8v_val", dw]
            ],
            [
                'if',
                ['!=', ['and', ['or', ['val->i64', off_v], ['val->i64', cnt_v]], 7], 0],
                [tailcall, "rt_prim_oob_val"]
            ],
            [
                'let',
                [
                    [off, i64, [sar, ['val->i64', off_v], 3]],
                    [cnt, i64, [sar, ['val->i64', cnt_v], 3]],
                    [dlen, i64, [load, i64, ['i64->ptr', dw], 3]]
                ],
                ['if', ['or', ['u>', off, dlen], ['u>', cnt, ['-', dlen, off]]], [tailcall, "rt_prim_oob_val"]],
                ['if', ['!=', ['and', ['val->i64', byte_v], 7], 0], [tailcall, "rt_w1d_err_not_num_val"]],
                ['if', ['==', cnt, 0], [ret, dst]],
                [
                    'let',
                    [
                        [bv, i8, [trunc, i8, [sar, ['val->i64', byte_v], 3]]],
                        [sb, i64, ['tc-load', sandbox]],
                        [obj, i64, 0]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['!=', affine, 0],
                            ['!=', sb, 2],
                            ['==', [call, "rt_w1d_vec_writable", ['-', ['val->i64', dst], 5]], 1]
                        ],
                        ['set!', obj, ['-', ['val->i64', dst], 5]],
                        [
                            'let',
                            [[total, i64, ['and', ['+', dlen, 23], -8]]],
                            [
                                'if',
                                ['==', sb, 2],
                                ['call-void', "rt_w1d_sb_charge", ['+', 1, ['+', [shr, total, 6], [shr, cnt, 6]]]]
                            ],
                            ['set!', obj, [call, "rt_alloc", total]],
                            [
                                'let',
                                [[dsrc, i64, ['-', ['val->i64', dst], 5]]],
                                [memcpy, ['i64->ptr', ['+', obj, 8]], ['i64->ptr', ['+', dsrc, 8]], ['-', total, 8]],
                                [store, i64, ['i64->ptr', obj], 0, ['and', [load, i64, ['i64->ptr', dsrc], 0], -5]]
                            ]
                        ]
                    ],
                    [memset, ['i64->ptr', ['+', ['+', obj, 16], off]], bv, cnt],
                    [ret, ['i64->val', ['or', obj, 5]]]
                ]
            ]
        ]
    ].

%% Shared copy-first entry for (u8-vec-fill dst off count byte).
xa_air_rt_w1f_u8_vec_fill_routine() ->
    [
        routine,
        "rt_b_u8_vec_fill",
        [[dst, val], [off, val], [cnt, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [tailcall, "rt_w1f_u8_fill", dst, off, cnt, b, 0]
    ].

%% Affine in-place FBIP entry for (u8-vec-fill dst off count byte).
xa_air_rt_w1f_fbip_u8_vec_fill_routine() ->
    [
        routine,
        "rt_fbip_u8_vec_fill",
        [[dst, val], [off, val], [cnt, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        [tailcall, "rt_w1f_u8_fill", dst, off, cnt, b, 1]
    ].

%% Checked byte-range equality between two u8-vecs: (u8-vec-eq-range a a-off b b-off count) -> bool.
%% Validates both u8-vec receivers and unsigned bounds, charges Tier-1 sandbox fuel, and tailcalls the SIMD comparator.
xa_air_rt_w1f_u8_vec_eq_range_routine() ->
    [
        routine,
        "rt_b_u8_vec_eq_range",
        [[a, val], [aoff_v, val], [b, val], [boff_v, val], [cnt_v, val]],
        '->',
        [val],
        [
            'let',
            [[aw, i64, ['val->i64', a]], [bw, i64, ['val->i64', b]]],
            ['if', ['!=', ['and', aw, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", aw]],
            [
                'if',
                ['!=', ['and', [load, i64, ['i64->ptr', aw], -5], 248], 248],
                [tailcall, "rt_w1d_err_not_u8v_val", aw]
            ],
            ['if', ['!=', ['and', bw, 7], 5], [tailcall, "rt_w1d_err_not_u8v_val", bw]],
            [
                'if',
                ['!=', ['and', [load, i64, ['i64->ptr', bw], -5], 248], 248],
                [tailcall, "rt_w1d_err_not_u8v_val", bw]
            ],
            [
                'if',
                [
                    '!=',
                    ['and', ['or', ['val->i64', aoff_v], ['or', ['val->i64', boff_v], ['val->i64', cnt_v]]], 7],
                    0
                ],
                [tailcall, "rt_prim_oob_val"]
            ],
            [
                'let',
                [
                    [aoff, i64, [sar, ['val->i64', aoff_v], 3]],
                    [boff, i64, [sar, ['val->i64', boff_v], 3]],
                    [cnt, i64, [sar, ['val->i64', cnt_v], 3]],
                    [alen, i64, [load, i64, ['i64->ptr', aw], 3]],
                    [blen, i64, [load, i64, ['i64->ptr', bw], 3]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['u>', aoff, alen],
                        ['u>', boff, blen],
                        ['u>', cnt, ['-', alen, aoff]],
                        ['u>', cnt, ['-', blen, boff]]
                    ],
                    [tailcall, "rt_prim_oob_val"]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, cnt, 6]]]],
                ['if', ['==', cnt, 0], [ret, ['$alien:sym:true']]],
                ['if', ['and', ['==', aw, bw], ['==', aoff, boff]], [ret, ['$alien:sym:true']]],
                [tailcall, "rt_w1d_eq_bytes_val", ['+', ['+', aw, 11], aoff], cnt, ['+', ['+', bw, 11], boff], cnt]
            ]
        ]
    ].

%% Assembles all fd I/O, CRC32C, IEEE CRC-32, Adler-32, and u8-vec word/copy/fill routines into one flat list.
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
        xa_air_rt_w1f_crc32c_str_routine(),
        xa_air_rt_w1f_media_hw_probe_routine(),
        xa_air_rt_w1f_crc32_ieee_hw_routine(),
        xa_air_rt_w1f_adler32_hw_routine(),
        xa_air_rt_w1f_media_hw_flags_routine(),
        xa_air_rt_w1f_crc32_ieee_sw_routine(),
        xa_air_rt_w1f_crc32_ieee_raw_routine(),
        xa_air_rt_w1f_crc32_ieee_u8_vec_routine(),
        xa_air_rt_w1f_crc32_ieee_str_routine(),
        xa_air_rt_w1f_adler32_sw_routine(),
        xa_air_rt_w1f_adler32_raw_routine(),
        xa_air_rt_w1f_adler32_update_routine(),
        xa_air_rt_w1f_adler32_combine_routine(),
        xa_air_rt_w1f_u8_vec_u16_at_routine(),
        xa_air_rt_w1f_u8_vec_u32_at_routine(),
        xa_air_rt_w1f_u8_vec_u56_at_routine(),
        xa_air_rt_w1f_u8_set_word_routine(),
        xa_air_rt_w1f_u8_vec_set_u16_routine(),
        xa_air_rt_w1f_fbip_u8_vec_set_u16_routine(),
        xa_air_rt_w1f_u8_vec_set_u32_routine(),
        xa_air_rt_w1f_fbip_u8_vec_set_u32_routine(),
        xa_air_rt_w1f_u8_vec_set_u56_routine(),
        xa_air_rt_w1f_fbip_u8_vec_set_u56_routine(),
        xa_air_rt_w1f_u8_copy_avx_routine(),
        xa_air_rt_w1f_u8_copy_routine(),
        xa_air_rt_w1f_u8_vec_copy_routine(),
        xa_air_rt_w1f_fbip_u8_vec_copy_routine(),
        xa_air_rt_w1f_u8_fill_routine(),
        xa_air_rt_w1f_u8_vec_fill_routine(),
        xa_air_rt_w1f_fbip_u8_vec_fill_routine(),
        xa_air_rt_w1f_u8_vec_eq_range_routine()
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

