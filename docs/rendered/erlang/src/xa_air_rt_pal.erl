% [Alien pure view (erlang) | 12 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_pal_open_flag_bit/1, xa_air_rt_pal_zeros/2, xa_air_rt_pal_concat_rev/2, xa_air_rt_pal_concat/1, xa_air_rt_pal_data/0, xa_air_rt_pal_core_routines/0, xa_air_rt_pal_fs_routines/0, xa_air_rt_pal_sync_net_routines/0, xa_air_rt_pal_compat_routines/0, xa_air_rt_pal_ffi_routines/0, xa_air_rt_pal_lib_routines/0, xa_air_rt_pal_routines/0]).

%% Return the canonical PAL open-flag bit for the named flag (for cross-target translation).
xa_pal_open_flag_bit(Name) ->
    case (Name =:= "rdonly") of
        true -> 0;
        false -> case (Name =:= "wronly") of
            true -> 1;
            false -> case (Name =:= "rdwr") of
                true -> 2;
                false -> case (Name =:= "creat") of
                    true -> 4;
                    false -> case (Name =:= "trunc") of
                        true -> 8;
                        false -> case (Name =:= "append") of
                            true -> 16;
                            false -> case (Name =:= "nonblock") of
                                true -> 32;
                                false -> case (Name =:= "cloexec") of
                                    true -> 64;
                                    false -> case (Name =:= "nofollow") of
                                        true -> 128;
                                        false -> case (Name =:= "directory") of
                                            true -> 256;
                                            false -> -1
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Build a list of n zero bytes tail-recursively for static zero-initialized AIR data buffers.
xa_air_rt_pal_zeros(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_air_rt_pal_zeros((N - 1), al_cons(0, Acc))
    end.

%% Tail-recursively flatten a list of routine lists into one list in declaration order.
xa_air_rt_pal_concat_rev(Groups, Acc) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> Acc;
        false -> xa_air_rt_pal_concat_rev(al_cdr(Groups), xa_rev_prepend(al_car(Groups), Acc))
    end.

%% Flatten PAL routine groups preserving declaration order.
xa_air_rt_pal_concat(Groups) ->
    lists:reverse(xa_air_rt_pal_concat_rev(Groups, nil)).

%% Return static AIR data declarations for tracked perm slabs, --lib lifecycle state, Darwin futex table, and FFI errors.
xa_air_rt_pal_data() ->
    [
        [data, "rt_perm_chunk_head", "raw", 0],
        [data, "rt_lib_lifecycle_lock", "raw", 0],
        [data, "rt_lib_init_state", "raw", 0],
        [data, "rt_lib_tc_count", "raw", 0],
        [data, "rt_lib_tc_key", "raw", 0],
        [data, "rt_has_fsgsbase", "raw", 0],
        [data, "rt_lib_init_errbuf", "bytes", xa_air_rt_pal_zeros(256, nil)],
        [data, "rt_pal_futex_table", "bytes", xa_air_rt_pal_zeros(8192, nil)],
        [data, "rt_d_sym_t", "string", "t"],
        [data, "rt_d_ffi_generic_err", "string", "Alien runtime error"],
        [data, "rt_d_ffi_null_ptr", "string", "FFI: null pointer\n"],
        [data, "rt_d_ffi_int_ovf", "string", "FFI: integer out of range\n"],
        [data, "rt_d_ffi_cstr_nul", "string", "FFI: string contains interior NUL byte\n"],
        [data, "rt_d_ffi_cstr_term", "string", "FFI: unterminated C string\n"],
        [data, "rt_d_ffi_oob", "string", "FFI: length or capacity out of bounds\n"],
        [data, "rt_d_ffi_ptr_ovf", "string", "FFI: pointer arithmetic overflow\n"],
        [data, "rt_d_lib_init_fail", "string", "alien_lib_init: initialization failed"],
        [data, "rt_d_lib_attach_fail", "string", "alien_lib: thread TC attach failed"],
        [data, "rt_d_lib_shutdown_msg", "string", "alien_lib: library has been shut down"]
    ].

%% Return PAL flag translation, 4-class error normalization, and memory management routines.
xa_air_rt_pal_core_routines() ->
    [
        [
            routine,
            "rt_pal_init_fsgsbase",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    'x86-64-linux',
                    [
                        'let',
                        [[hw2, i64, ['call-ext-raw', "getauxval", 0, 26]]],
                        [
                            'store-rel',
                            i64,
                            ['i64->ptr', ['sym-addr', "rt_has_fsgsbase"]],
                            0,
                            ['if', ['!=', ['and', hw2, 2], 0], 1, 0]
                        ],
                        [ret]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_pal_map_open_flags",
            [[pal_flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[out, i64, ['and', pal_flags, 3]]],
                [
                    impl,
                    [
                        apple,
                        ['if', ['!=', ['and', pal_flags, 4], 0], ['set!', out, ['or', out, 512]]],
                        ['if', ['!=', ['and', pal_flags, 8], 0], ['set!', out, ['or', out, 1024]]],
                        ['if', ['!=', ['and', pal_flags, 16], 0], ['set!', out, ['or', out, 8]]],
                        ['if', ['!=', ['and', pal_flags, 32], 0], ['set!', out, ['or', out, 4]]],
                        ['if', ['!=', ['and', pal_flags, 64], 0], ['set!', out, ['or', out, 16777216]]],
                        ['if', ['!=', ['and', pal_flags, 128], 0], ['set!', out, ['or', out, 256]]],
                        ['if', ['!=', ['and', pal_flags, 256], 0], ['set!', out, ['or', out, 1048576]]]
                    ],
                    [
                        'aarch64-linux',
                        ['if', ['!=', ['and', pal_flags, 4], 0], ['set!', out, ['or', out, 64]]],
                        ['if', ['!=', ['and', pal_flags, 8], 0], ['set!', out, ['or', out, 512]]],
                        ['if', ['!=', ['and', pal_flags, 16], 0], ['set!', out, ['or', out, 1024]]],
                        ['if', ['!=', ['and', pal_flags, 32], 0], ['set!', out, ['or', out, 2048]]],
                        ['if', ['!=', ['and', pal_flags, 64], 0], ['set!', out, ['or', out, 524288]]],
                        ['if', ['!=', ['and', pal_flags, 128], 0], ['set!', out, ['or', out, 32768]]],
                        ['if', ['!=', ['and', pal_flags, 256], 0], ['set!', out, ['or', out, 16384]]]
                    ],
                    [
                        portable,
                        ['if', ['!=', ['and', pal_flags, 4], 0], ['set!', out, ['or', out, 64]]],
                        ['if', ['!=', ['and', pal_flags, 8], 0], ['set!', out, ['or', out, 512]]],
                        ['if', ['!=', ['and', pal_flags, 16], 0], ['set!', out, ['or', out, 1024]]],
                        ['if', ['!=', ['and', pal_flags, 32], 0], ['set!', out, ['or', out, 2048]]],
                        ['if', ['!=', ['and', pal_flags, 64], 0], ['set!', out, ['or', out, 524288]]],
                        ['if', ['!=', ['and', pal_flags, 128], 0], ['set!', out, ['or', out, 131072]]],
                        ['if', ['!=', ['and', pal_flags, 256], 0], ['set!', out, ['or', out, 65536]]]
                    ]
                ],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_pal_map_os_errno",
            [[e, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    apple,
                    ['if', ['==', e, 35], [ret, 11]],
                    ['if', ['==', e, 63], [ret, 36]],
                    ['if', ['==', e, 78], [ret, 38]],
                    ['if', ['==', e, 54], [ret, 104]],
                    ['if', ['==', e, 60], [ret, 110]],
                    ['if', ['==', e, 61], [ret, 111]],
                    ['if', ['==', e, 36], [ret, 115]],
                    [ret, ['if', ['<=', e, 0], 22, e]]
                ],
                [portable, [ret, ['if', ['<=', e, 0], 22, e]]]
            ]
        ],
        [
            routine,
            "rt_pal_neg_errno",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[ep, i64, ['call-ext-raw', "__error", 0]]],
                        ['if', ['==', ep, 0], [ret, -22]],
                        [
                            'let',
                            [[e, i64, [sext, i64, [load, i32, ['i64->ptr', ep], 0]]]],
                            [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
                        ]
                    ]
                ],
                [portable, [ret, -22]]
            ]
        ],
        [
            routine,
            "rt_pal_neg_errno_raw",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[ep, i64, ['call-ext-raw', "__error", 0]]],
                        ['if', ['==', ep, 0], [ret, -22]],
                        [
                            'let',
                            [[e, i64, [sext, i64, [load, i32, ['i64->ptr', ep], 0]]]],
                            [ret, ['-', 0, [call, "rt_pal_map_os_errno", e]]]
                        ]
                    ]
                ],
                [portable, [ret, -22]]
            ]
        ],
        [
            routine,
            "rt_pal_mmap_anon",
            [[sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[m, i64, ['call-ext-raw', "mmap", 0, 0, sz, 3, 4098, -1, 0]]],
                        ['if', ['==', m, -1], [tailcall, "rt_pal_neg_errno"]],
                        [ret, m]
                    ]
                ],
                [portable, ['let', [[m, i64, [sys, mmap, 0, sz, 3, 34, -1, 0]]], [ret, m]]]
            ]
        ],
        [
            routine,
            "rt_pal_mmap_anon_raw",
            [[sz, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[m, i64, ['call-ext-raw', "mmap", 0, 0, sz, 3, 4098, -1, 0]]],
                        ['if', ['==', m, -1], [tailcall, "rt_pal_neg_errno_raw"]],
                        [ret, m]
                    ]
                ],
                [portable, ['let', [[m, i64, [sys, mmap, 0, sz, 3, 34, -1, 0]]], [ret, m]]]
            ]
        ],
        [
            routine,
            "rt_pal_munmap",
            [[addr, i64], [sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "munmap", 0, addr, sz]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, munmap, addr, sz]]]
            ]
        ],
        [
            routine,
            "rt_pal_munmap_raw",
            [[addr, i64], [sz, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "munmap", 0, addr, sz]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno_raw"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, munmap, addr, sz]]]
            ]
        ],
        [
            routine,
            "rt_pal_mprotect",
            [[addr, i64], [sz, i64], [prot, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "mprotect", 0, addr, sz, prot]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, mprotect, addr, sz, prot]]]
            ]
        ],
        [
            routine,
            "rt_pal_mmap_file_ro",
            [[fd, i64], [sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[m, i64, ['call-ext-raw', "mmap", 0, 0, sz, 1, 2, fd, 0]]],
                        ['if', ['==', m, -1], [tailcall, "rt_pal_neg_errno"]],
                        [ret, m]
                    ]
                ],
                [portable, [ret, [sys, mmap, 0, sz, 1, 2, fd, 0]]]
            ]
        ],
        [
            routine,
            "rt_pal_jit_wx",
            [[write_p, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    darwin,
                    [
                        'let',
                        [[prot_on, i64, ['if', ['!=', write_p, 0], 0, 1]]],
                        ['call-ext-raw-void', "pthread_jit_write_protect_np", 0, prot_on]
                    ]
                ],
                [ios, [ret]],
                [portable, [ret]]
            ]
        ]
    ].

%% Return PAL file, filesystem, time, RNG, and process routines.
xa_air_rt_pal_fs_routines() ->
    [
        [
            routine,
            "rt_pal_open",
            [[path, i64], [pal_flags, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[os_fl, i64, [call, "rt_pal_map_open_flags", pal_flags]]],
                [
                    impl,
                    [
                        apple,
                        [
                            'let',
                            [[fd, i64, ['call-ext-raw', "open", 2, path, os_fl, mode]]],
                            ['if', ['<', fd, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, fd]
                        ]
                    ],
                    [portable, [ret, [sys, openat, -100, path, os_fl, mode]]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_close",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "close", 0, fd]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, close, fd]]]
            ]
        ],
        [
            routine,
            "rt_pal_read",
            [[fd, i64], [buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "read", 0, fd, buf, n]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, read, fd, buf, n]]]
            ]
        ],
        [
            routine,
            "rt_pal_write",
            [[fd, i64], [buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "write", 0, fd, buf, n]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, write, fd, buf, n]]]
            ]
        ],
        [
            routine,
            "rt_pal_stat",
            [[path, i64], [nofollow, i64], [out_i, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [sb_i, i64, ['ptr->i64', [alloca, 160]]],
                            [
                                rc,
                                i64,
                                [
                                    'if',
                                    ['!=', nofollow, 0],
                                    ['call-ext-raw', "lstat", 0, path, sb_i],
                                    ['call-ext-raw', "stat", 0, path, sb_i]
                                ]
                            ]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let',
                            [[sbp, ptr, ['i64->ptr', sb_i]], [out, ptr, ['i64->ptr', out_i]]],
                            [store, i32, out, 0, [zext, i32, [load, i16, sbp, 4]]],
                            [store, i32, out, 4, [trunc, i32, 0]],
                            [store, i64, out, 8, [load, i64, sbp, 96]],
                            [store, i64, out, 16, [load, i64, sbp, 48]],
                            [store, i64, out, 24, [load, i64, sbp, 56]],
                            [ret, 0]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [[tmp, ptr, [alloca, 48]], [rc, i64, [call, "rt_w1s_stat_path", path, nofollow, tmp]]],
                        ['if', ['!=', rc, 0], [ret, rc]],
                        [
                            'let',
                            [[out, ptr, ['i64->ptr', out_i]]],
                            [store, i32, out, 0, [trunc, i32, [load, i64, tmp, 0]]],
                            [store, i32, out, 4, [trunc, i32, 0]],
                            [store, i64, out, 8, [load, i64, tmp, 8]],
                            [store, i64, out, 16, [load, i64, tmp, 16]],
                            [store, i64, out, 24, 0],
                            [ret, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_fstat",
            [[fd, i64], [out_i, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [[sb_i, i64, ['ptr->i64', [alloca, 160]]], [rc, i64, ['call-ext-raw', "fstat", 0, fd, sb_i]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let',
                            [[sbp, ptr, ['i64->ptr', sb_i]], [out, ptr, ['i64->ptr', out_i]]],
                            [store, i32, out, 0, [zext, i32, [load, i16, sbp, 4]]],
                            [store, i32, out, 4, [trunc, i32, 0]],
                            [store, i64, out, 8, [load, i64, sbp, 96]],
                            [store, i64, out, 16, [load, i64, sbp, 48]],
                            [store, i64, out, 24, [load, i64, sbp, 56]],
                            [ret, 0]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [[tmp, ptr, [alloca, 48]], [rc, i64, [call, "rt_w1s_stat_fd", fd, tmp]]],
                        ['if', ['!=', rc, 0], [ret, rc]],
                        [
                            'let',
                            [[out, ptr, ['i64->ptr', out_i]]],
                            [store, i32, out, 0, [trunc, i32, [load, i64, tmp, 0]]],
                            [store, i32, out, 4, [trunc, i32, 0]],
                            [store, i64, out, 8, [load, i64, tmp, 8]],
                            [store, i64, out, 16, [load, i64, tmp, 16]],
                            [store, i64, out, 24, 0],
                            [ret, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_mkdir",
            [[path, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "mkdir", 0, path, mode]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, mkdirat, -100, path, mode]]]
            ]
        ],
        [
            routine,
            "rt_pal_unlink",
            [[path, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "unlink", 0, path]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, unlinkat, -100, path, 0]]]
            ]
        ],
        [
            routine,
            "rt_pal_rename",
            [[src, i64], [dst, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "rename", 0, src, dst]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, renameat, -100, src, -100, dst]]]
            ]
        ],
        [
            routine,
            "rt_pal_readlink",
            [[path, i64], [buf, i64], [buflen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "readlink", 0, path, buf, buflen]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, readlinkat, -100, path, buf, buflen]]]
            ]
        ],
        [
            routine,
            "rt_pal_getcwd",
            [[buf, i64], [buflen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[p, i64, ['call-ext-raw', "getcwd", 0, buf, buflen]]],
                        ['if', ['==', p, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let',
                            [[n, i64, 0]],
                            [
                                while,
                                ['and', ['<', n, buflen], ['!=', [zext, i64, [load, i8, ['i64->ptr', ['+', buf, n]], 0]], 0]],
                                ['set!', n, ['+', n, 1]]
                            ],
                            [ret, ['+', n, 1]]
                        ]
                    ]
                ],
                [portable, [ret, [sys, getcwd, buf, buflen]]]
            ]
        ],
        [
            routine,
            "rt_pal_chmod",
            [[path, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "chmod", 0, path, mode]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, fchmodat, -100, path, mode, 0]]]
            ]
        ],
        [
            routine,
            "rt_pal_fcntl_nonblock",
            [[fd, i64], [on, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[fl, i64, ['call-ext-raw', "fcntl", 2, fd, 3]]],
                        ['if', ['<', fl, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let*',
                            [
                                [nfl, i64, ['if', ['!=', on, 0], ['or', fl, 4], ['and', fl, -5]]],
                                [rc, i64, ['call-ext-raw', "fcntl", 2, fd, 4, nfl]]
                            ],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, 0]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[fl, i64, [sys, fcntl, fd, 3, 0]]],
                        ['if', ['<', fl, 0], [ret, fl]],
                        [
                            'let',
                            [[nfl, i64, ['if', ['!=', on, 0], ['or', fl, 2048], ['and', fl, -2049]]]],
                            [ret, [sys, fcntl, fd, 4, nfl]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_fcntl_cloexec",
            [[fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "fcntl", 2, fd, 2, 1]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, fcntl, fd, 2, 1]]]
            ]
        ],
        [
            routine,
            "rt_pal_clock_ns",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [[ts_i, i64, ['ptr->i64', [alloca, 16]]], [rc, i64, ['call-ext-raw', "clock_gettime", 0, 6, ts_i]]],
                        ['if', ['<', rc, 0], [ret, 0]],
                        [
                            'let',
                            [[ts, ptr, ['i64->ptr', ts_i]]],
                            [ret, ['+', ['*', [load, i64, ts, 0], 1000000000], [load, i64, ts, 8]]]
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [[ts, ptr, [alloca, 16]], ['_rc', i64, [sys, clock_gettime, 1, ['ptr->i64', ts]]]],
                        [ret, ['+', ['*', [load, i64, ts, 0], 1000000000], [load, i64, ts, 8]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_nanosleep",
            [[ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<=', ns, 0], [ret, 0]],
            [
                'let*',
                [[ts_i, i64, ['ptr->i64', [alloca, 16]]], [ts, ptr, ['i64->ptr', ts_i]]],
                [store, i64, ts, 0, [sdiv, ns, 1000000000]],
                [store, i64, ts, 8, [srem, ns, 1000000000]],
                [
                    impl,
                    [
                        apple,
                        [
                            'let',
                            [[rc, i64, ['call-ext-raw', "nanosleep", 0, ts_i, 0]]],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, 0]
                        ]
                    ],
                    [portable, [ret, [sys, nanosleep, ts_i, 0]]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_getrandom",
            [[buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [apple, ['call-ext-raw-void', "arc4random_buf", 0, buf, n], [ret, n]],
                [portable, [ret, [sys, getrandom, buf, n, 0]]]
            ]
        ],
        [
            routine,
            "rt_pal_exit",
            [[code, i64]],
            '->',
            nil,
            [attrs, noguard],
            [impl, [apple, ['call-ext-raw-void', "_exit", 0, code]], [portable, ['sys-void', exit_group, code]]]
        ],
        [
            routine,
            "rt_pal_pipe",
            [[fds_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "pipe", 0, fds_ptr]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let',
                            [
                                [rfd, i64, [sext, i64, [load, i32, ['i64->ptr', fds_ptr], 0]]],
                                [wfd, i64, [sext, i64, [load, i32, ['i64->ptr', fds_ptr], 4]]]
                            ],
                            ['call-void', "rt_pal_fcntl_cloexec", rfd],
                            ['call-void', "rt_pal_fcntl_cloexec", wfd],
                            [ret, 0]
                        ]
                    ]
                ],
                [portable, [ret, [sys, pipe2, fds_ptr, 524288]]]
            ]
        ],
        [
            routine,
            "rt_pal_self_exe",
            [[buf, i64], [buflen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    darwin,
                    [
                        'let',
                        [[sz_i, i64, ['ptr->i64', [alloca, 8]]]],
                        [store, i32, ['i64->ptr', sz_i], 0, [trunc, i32, buflen]],
                        [
                            'let',
                            [[rc, i64, ['call-ext-raw', "_NSGetExecutablePath", 0, buf, sz_i]]],
                            ['if', ['!=', rc, 0], [ret, -34]],
                            [
                                'let',
                                [[n, i64, 0]],
                                [
                                    while,
                                    ['and', ['<', n, buflen], ['!=', [zext, i64, [load, i8, ['i64->ptr', ['+', buf, n]], 0]], 0]],
                                    ['set!', n, ['+', n, 1]]
                                ],
                                [ret, n]
                            ]
                        ]
                    ]
                ],
                [ios, [ret, -38]],
                [portable, [ret, -38]]
            ]
        ],
        [
            routine,
            "rt_pal_posix_spawn",
            [[pid_out, i64], [path, i64], [file_actions, i64], [attrp, i64], [argv, i64], [envp, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    darwin,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "posix_spawn", 0, pid_out, path, file_actions, attrp, argv, envp]]],
                        ['if', ['!=', rc, 0], [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc]]]],
                        [ret, 0]
                    ]
                ],
                [ios, [ret, -38]],
                [portable, [ret, -38]]
            ]
        ]
    ].

%% Return PAL threading, stack bounds, Darwin 64-bucket futex parking table, and socket routines.
xa_air_rt_pal_sync_net_routines() ->
    [
        [
            routine,
            "rt_pal_thread_spawn",
            [[fn_ptr, i64], [arg, i64], [out_tid, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "pthread_create", 0, out_tid, 0, fn_ptr, arg]]],
                        ['if', ['!=', rc, 0], [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc]]]],
                        [ret, 0]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[rc, i64, [call, "rt_clone_thread", fn_ptr, arg, out_tid, 0]]],
                        ['if', ['<', rc, 0], [ret, rc]],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_tid",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [tid_i, i64, ['ptr->i64', [alloca, 8]]],
                            ['_rc', i64, ['call-ext-raw', "pthread_threadid_np", 0, 0, tid_i]]
                        ],
                        [ret, [load, i64, ['i64->ptr', tid_i], 0]]
                    ]
                ],
                [portable, [ret, [sys, gettid]]]
            ]
        ],
        [
            routine,
            "rt_pal_stack_limit",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [self, i64, ['call-ext-raw', "pthread_self", 0]],
                            [top, i64, ['call-ext-raw', "pthread_get_stackaddr_np", 0, self]],
                            [sz, i64, ['call-ext-raw', "pthread_get_stacksize_np", 0, self]]
                        ],
                        ['if', ['and', ['u>', top, sz], ['u>', sz, 131072]], [ret, ['+', ['-', top, sz], 65536]]],
                        [ret, ['-', ['fp-get'], 524288]]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[lim, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_main_stk_limit"]], 0]]],
                        ['if', ['!=', lim, 0], [ret, lim]],
                        [ret, ['-', ['fp-get'], 6291456]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_stack_limit_raw",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    static,
                    [
                        'let',
                        [[lim, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_main_stk_limit"]], 0]]],
                        ['if', ['!=', lim, 0], [ret, lim]],
                        [ret, ['-', ['fp-get'], 524288]]
                    ]
                ],
                [
                    apple,
                    [
                        'let*',
                        [
                            [self, i64, ['call-ext-raw', "pthread_self", 0]],
                            [top, i64, ['call-ext-raw', "pthread_get_stackaddr_np", 0, self]],
                            [sz, i64, ['call-ext-raw', "pthread_get_stacksize_np", 0, self]]
                        ],
                        ['if', ['and', ['u>', top, sz], ['u>', sz, 131072]], [ret, ['+', ['-', top, sz], 65536]]],
                        [ret, ['-', ['fp-get'], 524288]]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [
                            [attr_i, i64, ['ptr->i64', [alloca, 64]]],
                            [addr_i, i64, ['ptr->i64', [alloca, 8]]],
                            [sz_i, i64, ['ptr->i64', [alloca, 8]]],
                            [self, i64, ['call-ext-raw', "pthread_self", 0]],
                            [rc1, i64, ['call-ext-raw', "pthread_getattr_np", 0, self, attr_i]]
                        ],
                        [
                            'if',
                            ['==', rc1, 0],
                            [
                                'let',
                                [[rc2, i64, ['call-ext-raw', "pthread_attr_getstack", 0, attr_i, addr_i, sz_i]]],
                                ['call-ext-raw-void', "pthread_attr_destroy", 0, attr_i],
                                [
                                    'if',
                                    ['==', rc2, 0],
                                    [
                                        'let',
                                        [[base, i64, [load, i64, ['i64->ptr', addr_i], 0]], [sz, i64, [load, i64, ['i64->ptr', sz_i], 0]]],
                                        ['if', ['and', ['!=', base, 0], ['u>', sz, 131072]], [ret, ['+', base, 65536]]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, ['-', ['fp-get'], 524288]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_sched_yield",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [impl, [apple, ['call-ext-raw-void', "sched_yield", 0]], [portable, ['sys-void', sched_yield]]]
        ],
        [
            routine,
            "rt_pal_futex_table_init",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[base, i64, ['sym-addr', "rt_pal_futex_table"]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, 64],
                            [
                                'let*',
                                [[b, i64, ['+', base, [shl, i, 7]]], [rc1, i64, ['call-ext-raw', "pthread_mutex_init", 0, b, 0]]],
                                [
                                    'if',
                                    ['!=', rc1, 0],
                                    [
                                        progn,
                                        [
                                            'let',
                                            [[j, i64, ['-', i, 1]]],
                                            [
                                                while,
                                                ['>=', j, 0],
                                                [
                                                    'let',
                                                    [[bj, i64, ['+', base, [shl, j, 7]]]],
                                                    ['call-ext-raw-void', "pthread_cond_destroy", 0, ['+', bj, 64]],
                                                    ['call-ext-raw-void', "pthread_mutex_destroy", 0, bj],
                                                    [store, i64, ['i64->ptr', ['+', bj, 112]], 0, 0]
                                                ],
                                                ['set!', j, ['-', j, 1]]
                                            ]
                                        ],
                                        [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc1]]]
                                    ]
                                ],
                                [
                                    'let',
                                    [[rc2, i64, ['call-ext-raw', "pthread_cond_init", 0, ['+', b, 64], 0]]],
                                    [
                                        'if',
                                        ['!=', rc2, 0],
                                        [
                                            progn,
                                            ['call-ext-raw-void', "pthread_mutex_destroy", 0, b],
                                            [
                                                'let',
                                                [[j, i64, ['-', i, 1]]],
                                                [
                                                    while,
                                                    ['>=', j, 0],
                                                    [
                                                        'let',
                                                        [[bj, i64, ['+', base, [shl, j, 7]]]],
                                                        ['call-ext-raw-void', "pthread_cond_destroy", 0, ['+', bj, 64]],
                                                        ['call-ext-raw-void', "pthread_mutex_destroy", 0, bj],
                                                        [store, i64, ['i64->ptr', ['+', bj, 112]], 0, 0]
                                                    ],
                                                    ['set!', j, ['-', j, 1]]
                                                ]
                                            ],
                                            [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc2]]]
                                        ]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', ['+', b, 112]], 0, 1]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_futex_table_destroy",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[base, i64, ['sym-addr', "rt_pal_futex_table"]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, 64],
                            [
                                'let',
                                [[b, i64, ['+', base, [shl, i, 7]]]],
                                [
                                    'if',
                                    ['!=', [load, i64, ['i64->ptr', ['+', b, 112]], 0], 0],
                                    [
                                        progn,
                                        ['call-ext-raw-void', "pthread_cond_destroy", 0, ['+', b, 64]],
                                        ['call-ext-raw-void', "pthread_mutex_destroy", 0, b],
                                        [store, i64, ['i64->ptr', ['+', b, 112]], 0, 0]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_pal_futex_wait",
            [[addr, i64], [expected, i64], [timeout_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [idx, i64, ['and', [shr, addr, 3], 63]],
                            [b, i64, ['+', ['sym-addr', "rt_pal_futex_table"], [shl, idx, 7]]],
                            [rc_lk, i64, ['call-ext-raw', "pthread_mutex_lock", 0, b]]
                        ],
                        ['if', ['!=', rc_lk, 0], [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc_lk]]]],
                        [
                            'let',
                            [
                                [cur, i64, [sext, i64, ['load-acq', i32, ['i64->ptr', addr], 0]]],
                                [exp32, i64, [sext, i64, [trunc, i32, expected]]]
                            ],
                            ['if', ['!=', cur, exp32], [progn, ['call-ext-raw-void', "pthread_mutex_unlock", 0, b], [ret, -11]]]
                        ],
                        [
                            'if',
                            ['<', timeout_ns, -1],
                            [progn, ['call-ext-raw-void', "pthread_mutex_unlock", 0, b], [ret, -22]]
                        ],
                        [
                            'let',
                            [[rc_w, i64, 0]],
                            [
                                'if',
                                ['==', timeout_ns, -1],
                                ['set!', rc_w, ['call-ext-raw', "pthread_cond_wait", 0, ['+', b, 64], b]],
                                [
                                    'let*',
                                    [[ts_i, i64, ['ptr->i64', [alloca, 16]]], [ts, ptr, ['i64->ptr', ts_i]]],
                                    [store, i64, ts, 0, [sdiv, timeout_ns, 1000000000]],
                                    [store, i64, ts, 8, [srem, timeout_ns, 1000000000]],
                                    ['set!', rc_w, ['call-ext-raw', "pthread_cond_timedwait_relative_np", 0, ['+', b, 64], b, ts_i]]
                                ]
                            ],
                            ['call-ext-raw-void', "pthread_mutex_unlock", 0, b],
                            ['if', ['==', rc_w, 0], [ret, 0]],
                            [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc_w]]]
                        ]
                    ]
                ],
                [
                    portable,
                    ['if', ['<', timeout_ns, -1], [ret, -22]],
                    [
                        'if',
                        ['==', timeout_ns, -1],
                        [ret, [sys, futex, addr, 128, expected, 0, 0, 0]],
                        [
                            'let*',
                            [[ts, ptr, [alloca, 16]]],
                            [store, i64, ts, 0, [sdiv, timeout_ns, 1000000000]],
                            [store, i64, ts, 8, [srem, timeout_ns, 1000000000]],
                            [ret, [sys, futex, addr, 128, expected, ['ptr->i64', ts], 0, 0]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_futex_wake",
            [[addr, i64], [count, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [idx, i64, ['and', [shr, addr, 3], 63]],
                            [b, i64, ['+', ['sym-addr', "rt_pal_futex_table"], [shl, idx, 7]]],
                            [rc_lk, i64, ['call-ext-raw', "pthread_mutex_lock", 0, b]]
                        ],
                        ['if', ['!=', rc_lk, 0], [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc_lk]]]],
                        [
                            'let',
                            [
                                [
                                    rc_w,
                                    i64,
                                    [
                                        'if',
                                        ['==', count, 1],
                                        ['call-ext-raw', "pthread_cond_signal", 0, ['+', b, 64]],
                                        ['call-ext-raw', "pthread_cond_broadcast", 0, ['+', b, 64]]
                                    ]
                                ]
                            ],
                            ['call-ext-raw-void', "pthread_mutex_unlock", 0, b],
                            ['if', ['==', rc_w, 0], [ret, 0]],
                            [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc_w]]]
                        ]
                    ]
                ],
                [portable, [ret, [sys, futex, addr, 129, count, 0, 0, 0]]]
            ]
        ],
        [
            routine,
            "rt_pal_sockaddr_to_darwin",
            [[src, i64], [slen, i64], [dst, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['==', src, 0], ['<', slen, 2], ['>', slen, 128]], [ret, src]],
            [memcpy, ['i64->ptr', dst], ['i64->ptr', src], slen],
            [
                'let',
                [
                    [b0, i64, [zext, i64, [load, i8, ['i64->ptr', dst], 0]]],
                    [b1, i64, [zext, i64, [load, i8, ['i64->ptr', dst], 1]]]
                ],
                [
                    'if',
                    ['and', ['==', b1, 0], ['or', ['==', b0, 1], ['==', b0, 2]]],
                    [
                        progn,
                        [store, i8, ['i64->ptr', dst], 0, [trunc, i8, slen]],
                        [store, i8, ['i64->ptr', dst], 1, [trunc, i8, b0]]
                    ]
                ]
            ],
            [ret, dst]
        ],
        [
            routine,
            "rt_pal_socket",
            [[domain, i64], [stype, i64], [proto, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [base_ty, i64, ['and', stype, 255]],
                            [want_nb, b1, ['!=', ['and', stype, 2048], 0]],
                            [want_ce, b1, ['!=', ['and', stype, 524288], 0]],
                            [fd, i64, ['call-ext-raw', "socket", 0, domain, base_ty, proto]]
                        ],
                        ['if', ['<', fd, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let',
                            [[one_i, i64, ['ptr->i64', [alloca, 8]]]],
                            [store, i32, ['i64->ptr', one_i], 0, [trunc, i32, 1]],
                            ['call-ext-raw-void', "setsockopt", 0, fd, 65535, 4130, one_i, 4]
                        ],
                        ['if', want_ce, ['call-void', "rt_pal_fcntl_cloexec", fd]],
                        ['if', want_nb, ['call-void', "rt_pal_fcntl_nonblock", fd, 1]],
                        [ret, fd]
                    ]
                ],
                [portable, [ret, [sys, socket, domain, stype, proto]]]
            ]
        ],
        [
            routine,
            "rt_pal_bind",
            [[fd, i64], [addr, i64], [addrlen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [sa_i, i64, ['ptr->i64', [alloca, 128]]],
                            [p, i64, [call, "rt_pal_sockaddr_to_darwin", addr, addrlen, sa_i]],
                            [rc, i64, ['call-ext-raw', "bind", 0, fd, p, addrlen]]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, bind, fd, addr, addrlen]]]
            ]
        ],
        [
            routine,
            "rt_pal_listen",
            [[fd, i64], [backlog, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "listen", 0, fd, backlog]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, listen, fd, backlog]]]
            ]
        ],
        [
            routine,
            "rt_pal_accept",
            [[fd, i64], [addr, i64], [addrlen_ptr, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[cfd, i64, ['call-ext-raw', "accept", 0, fd, addr, addrlen_ptr]]],
                        ['if', ['<', cfd, 0], [tailcall, "rt_pal_neg_errno"]],
                        ['call-void', "rt_pal_fcntl_cloexec", cfd],
                        ['if', ['!=', ['and', flags, 2048], 0], ['call-void', "rt_pal_fcntl_nonblock", cfd, 1]],
                        [ret, cfd]
                    ]
                ],
                [portable, [ret, [sys, accept4, fd, addr, addrlen_ptr, flags]]]
            ]
        ],
        [
            routine,
            "rt_pal_connect",
            [[fd, i64], [addr, i64], [addrlen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [sa_i, i64, ['ptr->i64', [alloca, 128]]],
                            [p, i64, [call, "rt_pal_sockaddr_to_darwin", addr, addrlen, sa_i]],
                            [rc, i64, ['call-ext-raw', "connect", 0, fd, p, addrlen]]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, connect, fd, addr, addrlen]]]
            ]
        ],
        [
            routine,
            "rt_pal_sendto",
            [[fd, i64], [buf, i64], [n, i64], [flags, i64], [addr, i64], [addrlen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [sa_i, i64, ['ptr->i64', [alloca, 128]]],
                            [p, i64, ['if', ['!=', addr, 0], [call, "rt_pal_sockaddr_to_darwin", addr, addrlen, sa_i], 0]],
                            [dfl, i64, ['and', flags, -16385]],
                            [rc, i64, ['call-ext-raw', "sendto", 0, fd, buf, n, dfl, p, addrlen]]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, sendto, fd, buf, n, flags, addr, addrlen]]]
            ]
        ],
        [
            routine,
            "rt_pal_recvfrom",
            [[fd, i64], [buf, i64], [n, i64], [flags, i64], [addr, i64], [addrlen_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "recvfrom", 0, fd, buf, n, flags, addr, addrlen_ptr]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, recvfrom, fd, buf, n, flags, addr, addrlen_ptr]]]
            ]
        ],
        [
            routine,
            "rt_pal_setsockopt",
            [[fd, i64], [level, i64], [optname, i64], [optval, i64], [optlen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[dlvl, i64, ['if', ['==', level, 1], 65535, level]], [dopt, i64, optname]],
                        [
                            'if',
                            ['==', level, 1],
                            [
                                progn,
                                ['if', ['==', optname, 2], ['set!', dopt, 4]],
                                ['if', ['==', optname, 4], ['set!', dopt, 4103]],
                                ['if', ['==', optname, 20], ['set!', dopt, 4102]],
                                ['if', ['==', optname, 21], ['set!', dopt, 4101]]
                            ]
                        ],
                        [
                            'let',
                            [[rc, i64, ['call-ext-raw', "setsockopt", 0, fd, dlvl, dopt, optval, optlen]]],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, 0]
                        ]
                    ]
                ],
                [portable, [ret, [sys, setsockopt, fd, level, optname, optval, optlen]]]
            ]
        ],
        [
            routine,
            "rt_pal_getsockopt",
            [[fd, i64], [level, i64], [optname, i64], [optval, i64], [optlen_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[dlvl, i64, ['if', ['==', level, 1], 65535, level]], [dopt, i64, optname]],
                        [
                            'if',
                            ['==', level, 1],
                            [
                                progn,
                                ['if', ['==', optname, 2], ['set!', dopt, 4]],
                                ['if', ['==', optname, 4], ['set!', dopt, 4103]],
                                ['if', ['==', optname, 20], ['set!', dopt, 4102]],
                                ['if', ['==', optname, 21], ['set!', dopt, 4101]]
                            ]
                        ],
                        [
                            'let',
                            [[rc, i64, ['call-ext-raw', "getsockopt", 0, fd, dlvl, dopt, optval, optlen_ptr]]],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, 0]
                        ]
                    ]
                ],
                [portable, [ret, [sys, getsockopt, fd, level, optname, optval, optlen_ptr]]]
            ]
        ],
        [
            routine,
            "rt_pal_getsockname",
            [[fd, i64], [addr, i64], [addrlen_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [static, [ret, -38]],
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "getsockname", 0, fd, addr, addrlen_ptr]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "getsockname", 0, fd, addr, addrlen_ptr]]],
                        ['if', ['<', rc, 0], [ret, -22]],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_shutdown",
            [[fd, i64], [how, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "shutdown", 0, fd, how]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, shutdown, fd, how]]]
            ]
        ],
        [
            routine,
            "rt_pal_poll",
            [[fds, i64], [nfds, i64], [timeout_ms, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "poll", 0, fds, nfds, timeout_ms]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [
                    portable,
                    [
                        'if',
                        ['<', timeout_ms, 0],
                        [ret, [sys, ppoll, fds, nfds, 0, 0, 8]],
                        [
                            'let',
                            [[ts, ptr, [alloca, 16]]],
                            [store, i64, ts, 0, [sdiv, timeout_ms, 1000]],
                            [store, i64, ts, 8, ['*', [srem, timeout_ms, 1000], 1000000]],
                            [ret, [sys, ppoll, fds, nfds, ['ptr->i64', ts], 0, 8]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Return Apple syscall compatibility bridges used when legacy Linux (sys ...) forms lower on Darwin/iOS.
xa_air_rt_pal_compat_routines() ->
    [
        [
            routine,
            "rt_pal_sys_mmap",
            [[addr, i64], [sz, i64], [prot, i64], [flags, i64], [fd, i64], [off, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[dfl, i64, 2]],
                        ['if', ['!=', ['and', flags, 32], 0], ['set!', dfl, ['or', dfl, 4096]]],
                        [
                            'let',
                            [[m, i64, ['call-ext-raw', "mmap", 0, addr, sz, prot, dfl, fd, off]]],
                            ['if', ['==', m, -1], [tailcall, "rt_pal_neg_errno"]],
                            [ret, m]
                        ]
                    ]
                ],
                [portable, [ret, [sys, mmap, addr, sz, prot, flags, fd, off]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_openat",
            [[dirfd, i64], [path, i64], [lfl, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[pfl, i64, ['and', lfl, 3]]],
                        ['if', ['!=', ['and', lfl, 64], 0], ['set!', pfl, ['or', pfl, 4]]],
                        ['if', ['!=', ['and', lfl, 512], 0], ['set!', pfl, ['or', pfl, 8]]],
                        ['if', ['!=', ['and', lfl, 1024], 0], ['set!', pfl, ['or', pfl, 16]]],
                        ['if', ['!=', ['and', lfl, 2048], 0], ['set!', pfl, ['or', pfl, 32]]],
                        ['if', ['!=', ['and', lfl, 524288], 0], ['set!', pfl, ['or', pfl, 64]]],
                        ['if', ['!=', ['and', lfl, 131072], 0], ['set!', pfl, ['or', pfl, 128]]],
                        ['if', ['!=', ['and', lfl, 65536], 0], ['set!', pfl, ['or', pfl, 256]]],
                        [tailcall, "rt_pal_open", path, pfl, mode]
                    ]
                ],
                [portable, [ret, [sys, openat, dirfd, path, lfl, mode]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_getrandom",
            [[buf, i64], [n, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_getrandom", buf, n]
        ],
        [
            routine,
            "rt_pal_sys_clock_gettime",
            [[clk, i64], [ts_i, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [dclk, i64, ['if', ['==', clk, 1], 6, clk]],
                            [rc, i64, ['call-ext-raw', "clock_gettime", 0, dclk, ts_i]]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, clock_gettime, clk, ts_i]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_nanosleep",
            [[req, i64], ['rem', i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "nanosleep", 0, req, 'rem']]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, nanosleep, req, 'rem']]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_futex",
            [[addr, i64], [op, i64], [val, i64], [ts_i, i64], [u2, i64], [v3, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cmd, i64, ['and', op, 127]]],
                [
                    'if',
                    ['==', cmd, 0],
                    [
                        'if',
                        ['==', ts_i, 0],
                        [tailcall, "rt_pal_futex_wait", addr, val, -1],
                        [
                            'let*',
                            [
                                [tp, ptr, ['i64->ptr', ts_i]],
                                [ns, i64, ['+', ['*', [load, i64, tp, 0], 1000000000], [load, i64, tp, 8]]]
                            ],
                            [tailcall, "rt_pal_futex_wait", addr, val, ns]
                        ]
                    ]
                ],
                ['if', ['==', cmd, 1], [tailcall, "rt_pal_futex_wake", addr, val]],
                [ret, -38]
            ]
        ],
        [
            routine,
            "rt_pal_sys_fcntl",
            [[fd, i64], [cmd, i64], [arg, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    ['if', ['==', cmd, 2], [tailcall, "rt_pal_fcntl_cloexec", fd]],
                    [
                        'if',
                        ['==', cmd, 3],
                        [
                            'let',
                            [[fl, i64, ['call-ext-raw', "fcntl", 2, fd, 3]]],
                            ['if', ['<', fl, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, ['if', ['!=', ['and', fl, 4], 0], 2048, 0]]
                        ]
                    ],
                    [
                        'if',
                        ['==', cmd, 4],
                        [tailcall, "rt_pal_fcntl_nonblock", fd, ['if', ['!=', ['and', arg, 2048], 0], 1, 0]]
                    ],
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "fcntl", 2, fd, cmd, arg]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, fcntl, fd, cmd, arg]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_accept4",
            [[fd, i64], [addr, i64], [addrlen, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_accept", fd, addr, addrlen, flags]
        ],
        [
            routine,
            "rt_pal_sys_ppoll",
            [[fds, i64], [nfds, i64], [ts_i, i64], [sm, i64], [ssz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['==', ts_i, 0],
                [tailcall, "rt_pal_poll", fds, nfds, -1],
                [
                    'let*',
                    [
                        [tp, ptr, ['i64->ptr', ts_i]],
                        [ms, i64, ['+', ['*', [load, i64, tp, 0], 1000], [sdiv, [load, i64, tp, 8], 1000000]]]
                    ],
                    [tailcall, "rt_pal_poll", fds, nfds, ms]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_sys_pipe2",
            [[fds, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_pipe", fds]
        ],
        [
            routine,
            "rt_pal_sys_mkdirat",
            [[dirfd, i64], [path, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_mkdir", path, mode]
        ],
        [
            routine,
            "rt_pal_sys_unlinkat",
            [[dirfd, i64], [path, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_unlink", path]
        ],
        [
            routine,
            "rt_pal_sys_renameat",
            [[d1, i64], [src, i64], [d2, i64], [dst, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_rename", src, dst]
        ],
        [
            routine,
            "rt_pal_sys_readlinkat",
            [[dirfd, i64], [path, i64], [buf, i64], [buflen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_readlink", path, buf, buflen]
        ],
        [
            routine,
            "rt_pal_sys_fchmod",
            [[fd, i64], [mode, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "fchmod", 0, fd, mode]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, fchmod, fd, mode]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_fchmodat",
            [[dirfd, i64], [path, i64], [mode, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_chmod", path, mode]
        ],
        [
            routine,
            "rt_pal_sys_wait4",
            [[pid, i64], [st_ptr, i64], [opts, i64], [ru, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "waitpid", 0, pid, st_ptr, opts]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, wait4, pid, st_ptr, opts, ru]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_kill",
            [[pid, i64], [sig, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "kill", 0, pid, sig]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, kill, pid, sig]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_dup3",
            [[oldfd, i64], [newfd, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "dup2", 0, oldfd, newfd]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, dup3, oldfd, newfd, flags]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_ioctl",
            [[fd, i64], [req, i64], [arg, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, ['call-ext-raw', "ioctl", 2, fd, req, arg]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, ioctl, fd, req, arg]]]
            ]
        ],
        [routine, "rt_pal_sys_enosys0", nil, '->', [i64], [attrs, noguard], [ret, -38]],
        [routine, "rt_pal_sys_enosys2", [[a0, i64], [a1, i64]], '->', [i64], [attrs, noguard], [ret, -38]],
        [
            routine,
            "rt_pal_sys_enosys3",
            [[a0, i64], [a1, i64], [a2, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_enosys4",
            [[a0, i64], [a1, i64], [a2, i64], [a3, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_enosys5",
            [[a0, i64], [a1, i64], [a2, i64], [a3, i64], [a4, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_sigaction",
            [[sig, i64], [act, i64], [oldact, i64], [sigsetsize, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_prlimit64",
            [[pid, i64], [res, i64], [newlim, i64], [oldlim, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_getrlimit",
            [[res, i64], [rlim, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_statx",
            [[dirfd, i64], [path, i64], [flags, i64], [mask, i64], [out_buf, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ],
        [
            routine,
            "rt_pal_sys_fstatat",
            [[dirfd, i64], [path, i64], [out_buf, i64], [flags, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ]
    ].

%% Return FFI value marshaling, cleanup unwind, error buffer, and foreign-memory builtins (§3.2).
xa_air_rt_pal_ffi_routines() ->
    [
        [
            routine,
            "rt_ffi_trap_msg",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard],
            [tailcall, "rt_fatal_str", msg]
        ],
        [
            routine,
            "rt_ffi_i64_to_val",
            [[x, i64]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_i64_to_val", x]
        ],
        [
            routine,
            "rt_ffi_u64_to_val",
            [[x, i64]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_u64_to_val", x]
        ],
        [
            routine,
            "rt_ffi_val_to_i64",
            [[v, val]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_val_to_raw_i64", v]
        ],
        [
            routine,
            "rt_ffi_val_to_u64",
            [[v, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                [
                    'if',
                    ['==', tg, 0],
                    [
                        'let',
                        [[n, i64, [sar, w, 3]]],
                        ['if', ['<', n, 0], [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, 0]]],
                        [ret, n]
                    ]
                ],
                ['if', ['!=', tg, 6], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [
                    'let*',
                    [
                        [obj, i64, ['-', w, 6]],
                        [sign, i64, [load, i64, ['i64->ptr', obj], 8]],
                        [nl, i64, [load, i64, ['i64->ptr', obj], 16]]
                    ],
                    [
                        'if',
                        ['or', ['<', sign, 0], ['u>', nl, 2]],
                        [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, 0]]
                    ],
                    [
                        'let',
                        [[u, i64, 0]],
                        [
                            'if',
                            ['>', nl, 0],
                            [
                                'let',
                                [[lp, ptr, ['i64->ptr', ['+', obj, 24]]]],
                                ['set!', u, [zext, i64, [load, i32, lp, 0]]],
                                ['if', ['==', nl, 2], ['set!', u, ['or', u, [shl, [zext, i64, [load, i32, lp, 4]], 32]]]]
                            ]
                        ],
                        [ret, u]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_val_to_i32",
            [[v, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[x, i64, [call, "rt_ffi_val_to_i64", v]]],
                [
                    'if',
                    ['or', ['<', x, -2147483648], ['>', x, 2147483647]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, 0]]
                ],
                [ret, x]
            ]
        ],
        [
            routine,
            "rt_ffi_val_to_u32",
            [[v, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[x, i64, [call, "rt_ffi_val_to_u64", v]]],
                [
                    'if',
                    ['u>', x, 4294967295],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, 0]]
                ],
                [ret, x]
            ]
        ],
        [
            routine,
            "rt_ffi_val_to_f64",
            [[v, val]],
            '->',
            [f64],
            [attrs, noguard],
            [tailcall, "rt_f64_unbox", v]
        ],
        [
            routine,
            "rt_ffi_val_to_f32",
            [[v, val]],
            '->',
            [f32],
            [attrs, noguard],
            ['let', [[d, f64, [call, "rt_f64_unbox", v]]], [ret, ['f64->f32', d]]]
        ],
        [
            routine,
            "rt_ffi_val_to_bool",
            [[v, val]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', ['val->i64', v], 7], [ret, 0], [ret, 1]]
        ],
        [routine, "rt_ffi_box_f64", [[x, f64]], '->', [val], [attrs, noguard], [tailcall, "rt_f64_box", x]],
        [
            routine,
            "rt_ffi_bool_to_val",
            [[b, i64]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', b, 0], [ret, [nil]], [ret, [load, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0]]]
        ],
        [
            routine,
            "rt_ffi_cstr_to_val",
            [[p, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['==', p, 0],
                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
            ],
            [
                'let',
                [[n, i64, 0], [found, i64, 0]],
                [
                    while,
                    ['<', n, 16777216],
                    [
                        'if',
                        ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', p, n]], 0]], 0],
                        [progn, ['set!', found, 1], [break]]
                    ],
                    ['set!', n, ['+', n, 1]]
                ],
                [
                    'if',
                    ['==', found, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_cstr_term"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [[s, val, [call, "rt_str_alloc", n]], [dst, i64, ['+', ['-', ['val->i64', s], 2], 16]]],
                    ['if', ['>', n, 0], [memcpy, ['i64->ptr', dst], ['i64->ptr', p], n]],
                    [ret, s]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_val_to_cstr_buf",
            [[v, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', v]]],
                ['if', ['!=', ['and', w, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, 0]]],
                [
                    'let*',
                    [
                        [obj, i64, ['-', w, 2]],
                        [slen, i64, [load, i64, ['i64->ptr', obj], 8]],
                        [src, i64, ['+', obj, 16]],
                        [i, i64, 0]
                    ],
                    [
                        'if',
                        ['u>', slen, 268435456],
                        [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, 0]]
                    ],
                    [
                        while,
                        ['<', i, slen],
                        [
                            'if',
                            ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', src, i]], 0]], 0],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_cstr_nul"]], [ret, 0]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [
                        'let*',
                        [
                            [tot, i64, ['and', ['+', ['+', slen, 17], 4095], -4096]],
                            [m, i64, [call, "rt_pal_mmap_anon", tot]]
                        ],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                        [
                            'let',
                            [[prev, i64, ['tc-load', 'ffi-cleanup-top']]],
                            [store, i64, ['i64->ptr', m], 0, prev],
                            [store, i64, ['i64->ptr', m], 8, tot],
                            ['tc-store', 'ffi-cleanup-top', m]
                        ],
                        ['if', ['>', slen, 0], [memcpy, ['i64->ptr', ['+', m, 16]], ['i64->ptr', src], slen]],
                        [store, i8, ['i64->ptr', ['+', ['+', m, 16], slen]], 0, [trunc, i8, 0]],
                        [ret, ['+', m, 16]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_cleanup_pop_one",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cur, i64, ['tc-load', 'ffi-cleanup-top']]],
                [
                    'if',
                    ['!=', cur, 0],
                    [
                        'let',
                        [[prev, i64, [load, i64, ['i64->ptr', cur], 0]], [sz, i64, [load, i64, ['i64->ptr', cur], 8]]],
                        ['tc-store', 'ffi-cleanup-top', prev],
                        ['call-void', "rt_pal_munmap_raw", cur, sz]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_cleanup_unwind",
            [[target_top, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cur, i64, ['tc-load', 'ffi-cleanup-top']]],
                [
                    while,
                    ['and', ['!=', cur, 0], ['!=', cur, target_top]],
                    [
                        'let',
                        [[prev, i64, [load, i64, ['i64->ptr', cur], 0]], [sz, i64, [load, i64, ['i64->ptr', cur], 8]]],
                        ['tc-store', 'ffi-cleanup-top', prev],
                        ['call-void', "rt_pal_munmap_raw", cur, sz],
                        ['set!', cur, prev]
                    ]
                ],
                ['tc-store', 'ffi-cleanup-top', target_top]
            ]
        ],
        [
            routine,
            "rt_ffi_set_last_err",
            [[msg_ptr, i64], [msg_len, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [tc, i64, ['tc-load', base]],
                    [dst, i64, ['+', tc, 65536]],
                    [n, i64, ['if', ['<', msg_len, 0], 0, ['if', ['>', msg_len, 4095], 4095, msg_len]]]
                ],
                [
                    'if',
                    ['and', ['!=', msg_ptr, 0], ['>', n, 0]],
                    [memcpy, ['i64->ptr', dst], ['i64->ptr', msg_ptr], n]
                ],
                [store, i8, ['i64->ptr', ['+', dst, n]], 0, [trunc, i8, 0]],
                ['tc-store', 'ffi-last-err', 1]
            ]
        ],
        [
            routine,
            "rt_ffi_set_last_err_val",
            [[v, val]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                [
                    'if',
                    ['==', tg, 2],
                    [
                        'let*',
                        [[obj, i64, ['-', w, 2]], [slen, i64, [load, i64, ['i64->ptr', obj], 8]]],
                        ['call-void', "rt_ffi_set_last_err", ['+', obj, 16], slen],
                        [ret]
                    ]
                ],
                [
                    'let*',
                    [
                        [fb, i64, ['-', ['val->i64', [data, "rt_d_ffi_generic_err"]], 2]],
                        [fblen, i64, [load, i64, ['i64->ptr', fb], 8]]
                    ],
                    ['call-void', "rt_ffi_set_last_err", ['+', fb, 16], fblen]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_ptr_add_raw",
            [[p, i64], [off, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['==', p, 0],
                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, 0]]
            ],
            [
                'let',
                [[res, i64, ['+', p, off]]],
                [
                    'if',
                    ['and', ['>=', off, 0], ['u<', res, p]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_ptr_ovf"]], [ret, 0]]
                ],
                [
                    'if',
                    ['and', ['<', off, 0], ['u>', res, p]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_ptr_ovf"]], [ret, 0]]
                ],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_ffi_ptr_add",
            [[pv, val], [offv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [res, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                ],
                [tailcall, "rt_ffi_u64_to_val", res]
            ]
        ],
        [
            routine,
            "rt_ffi_read_bytes",
            [[pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [n, i64, [call, "rt_ffi_val_to_i64", nv]]],
                [
                    'if',
                    ['==', p, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['<', n, 0], ['u>', n, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [totb, i64, ['and', ['+', ['+', 16, n], 7], -8]],
                        [raw, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', raw]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 248]],
                    [store, i64, pp, 8, n],
                    [
                        'if',
                        ['>', n, 0],
                        [
                            progn,
                            [store, i64, pp, ['-', totb, 8], 0],
                            [memcpy, ['i64->ptr', ['+', raw, 16]], ['i64->ptr', p], n]
                        ]
                    ],
                    [ret, ['i64->val', ['or', raw, 5]]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_bytes",
            [[pv, val], [capv, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [cap, i64, [call, "rt_ffi_val_to_i64", capv]]],
                [
                    'if',
                    ['==', p, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[w, i64, ['val->i64', b]]],
                    ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_not_u8v", w], [ret, [nil]]]],
                    [
                        'let*',
                        [[obj, i64, ['-', w, 5]], [hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                        ['if', ['!=', ['and', hdr, 248], 248], [progn, ['call-void', "rt_err_not_u8v", w], [ret, [nil]]]],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', obj], 8]]],
                            [
                                'if',
                                ['or', ['<', cap, 0], ['u>', n, cap]],
                                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                            ],
                            ['if', ['>', n, 0], [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', obj, 16]], n]],
                            [tailcall, "rt_ffi_i64_to_val", n]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_read_str",
            [[pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [n, i64, [call, "rt_ffi_val_to_i64", nv]]],
                [
                    'if',
                    ['==', p, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['<', n, 0], ['u>', n, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [[s, val, [call, "rt_str_alloc", n]], [dst, i64, ['+', ['-', ['val->i64', s], 2], 16]]],
                    ['if', ['>', n, 0], [memcpy, ['i64->ptr', dst], ['i64->ptr', p], n]],
                    [ret, s]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_read_cstr",
            [[pv, val], [maxv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [max_n, i64, [call, "rt_ffi_val_to_i64", maxv]]],
                ['if', ['==', p, 0], [ret, [nil]]],
                [
                    'if',
                    ['<', max_n, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[lim, i64, ['if', ['>', max_n, 16777216], 16777216, max_n]], [n, i64, 0], [found, i64, 0]],
                    [
                        while,
                        ['<', n, lim],
                        [
                            'if',
                            ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', p, n]], 0]], 0],
                            [progn, ['set!', found, 1], [break]]
                        ],
                        ['set!', n, ['+', n, 1]]
                    ],
                    [
                        'if',
                        ['==', found, 0],
                        [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_cstr_term"]], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [[s, val, [call, "rt_str_alloc", n]], [dst, i64, ['+', ['-', ['val->i64', s], 2], 16]]],
                        ['if', ['>', n, 0], [memcpy, ['i64->ptr', dst], ['i64->ptr', p], n]],
                        [ret, s]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_read_i64",
            [[pv, val], [offv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]],
                    [x, i64, [load, i64, ['i64->ptr', addr], 0]]
                ],
                [tailcall, "rt_ffi_i64_to_val", x]
            ]
        ],
        [
            routine,
            "rt_ffi_write_i64",
            [[pv, val], [offv, val], [v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]],
                    [x, i64, [call, "rt_ffi_val_to_i64", v]]
                ],
                [store, i64, ['i64->ptr', addr], 0, x],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_ffi_read_f64",
            [[pv, val], [offv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]],
                    [x, f64, [load, f64, ['i64->ptr', addr], 0]]
                ],
                [tailcall, "rt_f64_box", x]
            ]
        ],
        [
            routine,
            "rt_ffi_write_f64",
            [[pv, val], [offv, val], [v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]],
                    [x, f64, [call, "rt_f64_unbox", v]]
                ],
                [store, f64, ['i64->ptr', addr], 0, x],
                [ret, [nil]]
            ]
        ]
    ].

%% Return linearizable --lib lifecycle routines (rt_lib_lifecycle_lock, init, attach, detach, shutdown, last_error).
xa_air_rt_pal_lib_routines() ->
    [
        [routine, "rt_lib_abi_version", nil, '->', [i64], [attrs, noguard, 'no-tc'], [ret, 1]],
        [
            routine,
            "rt_lib_lock_acquire",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[lp, ptr, ['i64->ptr', ['sym-addr', "rt_lib_lifecycle_lock"]]]],
                        [
                            while,
                            ['==', 1, 1],
                            ['let-mv', [[old, i64], [ok, b1]], [cas, i64, lp, 0, 0, 1], ['if', ok, [break]]],
                            ['spin-hint']
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_lock_release",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [portable, ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_lifecycle_lock"]], 0, 0]]
            ]
        ],
        [
            routine,
            "rt_lib_set_init_err",
            [[src_i, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[dst, i64, ['sym-addr', "rt_lib_init_errbuf"]], [i, i64, 0]],
                        [
                            'if',
                            ['!=', src_i, 0],
                            [
                                while,
                                ['<', i, 255],
                                [
                                    'let',
                                    [[b, i8, [load, i8, ['i64->ptr', ['+', src_i, i]], 0]]],
                                    ['if', ['==', [zext, i64, b], 0], [break]],
                                    [store, i8, ['i64->ptr', ['+', dst, i]], 0, b],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ]
                        ],
                        [store, i8, ['i64->ptr', ['+', dst, i]], 0, [trunc, i8, 0]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_free_perm_slabs",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[cur, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_perm_chunk_head"]], 0]]],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [sz, i64, [load, i64, ['i64->ptr', cur], 8]]],
                                ['call-void', "rt_pal_munmap_raw", cur, sz],
                                ['set!', cur, nxt]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_chunk_head"]], 0, 0],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_ptr"]], 0, 0],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_end"]], 0, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_tc_free",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['if', ['==', tc, 0], [ret]],
            ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
            ['call-void', "rt_w1s_fut_weak_release_all", tc, 1],
            [
                'let',
                [
                    [rb, i64, [load, i64, ['i64->ptr', ['+', tc, 120]], 0]],
                    [rcap, i64, [load, i64, ['i64->ptr', ['+', tc, 136]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', rb, 0], ['>', rcap, 0]],
                    ['call-void', "rt_pal_munmap_raw", rb, [shl, rcap, 3]]
                ]
            ],
            [
                'let',
                [
                    [os, i64, [load, i64, ['i64->ptr', ['+', tc, 40]], 0]],
                    [oe, i64, [load, i64, ['i64->ptr', ['+', tc, 48]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', os, 0], ['u>', oe, os]],
                    ['call-void', "rt_pal_munmap_raw", os, ['-', oe, os]]
                ]
            ],
            [
                'let',
                [
                    [as, i64, [load, i64, ['i64->ptr', ['+', tc, 64]], 0]],
                    [ae, i64, [load, i64, ['i64->ptr', ['+', tc, 72]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', as, 0], ['u>', ae, as]],
                    ['call-void', "rt_pal_munmap_raw", as, ['-', ae, as]]
                ]
            ],
            [
                'let',
                [
                    [ns, i64, [load, i64, ['i64->ptr', ['+', tc, 16]], 0]],
                    [ne, i64, [load, i64, ['i64->ptr', ['+', tc, 24]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', ns, 0], ['u>', ne, ns]],
                    ['call-void', "rt_pal_munmap_raw", ns, ['-', ne, ns]]
                ]
            ],
            ['call-void', "rt_pal_munmap_raw", tc, 131072]
        ],
        [
            routine,
            "rt_lib_tc_destroy",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    ['if', ['==', tc, 0], [ret]],
                    ['call-void', "rt_lib_tc_free", tc],
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        'let*',
                        [[cp, ptr, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]]], [c, i64, [load, i64, cp, 0]]],
                        ['if', ['>', c, 0], [store, i64, cp, 0, ['-', c, 1]]]
                    ],
                    ['call-void', "rt_lib_lock_release"]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_alloc_tc_raw",
            [[non_main, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[tc, i64, [call, "rt_pal_mmap_anon_raw", 131072]]],
                ['if', ['or', ['<=', tc, 0], ['u>', tc, -4096]], [ret, 0]],
                [
                    'let',
                    [[nur, i64, [call, "rt_pal_mmap_anon_raw", 4194304]]],
                    [
                        'if',
                        ['or', ['<=', nur, 0], ['u>', nur, -4096]],
                        [progn, ['call-void', "rt_pal_munmap_raw", tc, 131072], [ret, 0]]
                    ],
                    [store, i64, ['i64->ptr', tc], 0, tc],
                    [store, i64, ['i64->ptr', ['+', tc, 16]], 0, nur],
                    [store, i64, ['i64->ptr', ['+', tc, 24]], 0, ['+', nur, 4194304]],
                    [store, i64, ['i64->ptr', ['+', tc, 32]], 0, 4194304],
                    [store, i64, ['i64->ptr', ['+', tc, 80]], 0, 4194304],
                    [store, i64, ['i64->ptr', ['+', tc, 272]], 0, non_main],
                    [store, i64, ['i64->ptr', ['+', tc, 320]], 0, 3],
                    [store, i64, ['i64->ptr', ['+', tc, 70016]], 0, nur],
                    [store, i64, ['i64->ptr', ['+', tc, 70024]], 0, ['+', nur, 4194304]],
                    [
                        'let',
                        [[slim, i64, [call, "rt_pal_stack_limit_raw"]]],
                        [store, i64, ['i64->ptr', ['+', tc, 504]], 0, slim]
                    ],
                    [ret, tc]
                ]
            ]
        ],
        [
            routine,
            "rt_init_main_tc",
            [[argc, i64], [argv, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[nur, i64, [call, "rt_pal_mmap_anon_raw", 4194304]]],
                ['if', ['or', ['<=', nur, 0], ['u>', nur, -4096]], ['call-void', "rt_pal_exit", 1]],
                ['tc-store', 'nursery-start', nur],
                ['tc-store', 'nursery-end', ['+', nur, 4194304]],
                ['tc-store', 'nursery-size', 4194304],
                ['tc-store', 'semi-size', 4194304],
                ['tc-store', 'ffi-saved-hp', nur],
                ['tc-store', 'ffi-saved-hl', ['+', nur, 4194304]],
                ['hp-set', nur],
                ['hl-set', ['+', nur, 4194304]],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_cli_argc"]], 0, argc],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_cli_argv"]], 0, argv],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0, -7046029254386353131],
                [
                    'let',
                    [[tab, i64, [call, "rt_pal_mmap_anon_raw", 131072]]],
                    ['if', ['or', ['<=', tab, 0], ['u>', tab, -4096]], ['call-void', "rt_pal_exit", 1]],
                    [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, tab]
                ],
                [
                    store,
                    i64,
                    ['i64->ptr', ['sym-addr', "rt_val_empty_str"]],
                    0,
                    ['+', ['sym-addr', "rt_str_empty"], 2]
                ],
                [
                    'let',
                    [[tv, val, [call, "rt_intern_buf", ['+', ['-', ['val->i64', [data, "rt_d_sym_t"]], 2], 16], 1]]],
                    [store, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0, tv]
                ],
                ['tc-store', 'ffi-saved-hp', ['hp-get']],
                ['tc-store', 'ffi-saved-hl', ['hl-get']]
            ]
        ],
        [
            routine,
            "rt_lib_init_globals_on_tc",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [store, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0, -7046029254386353131],
            [
                'let',
                [[tab, i64, [call, "rt_pal_mmap_anon_raw", 131072]]],
                ['if', ['or', ['<=', tab, 0], ['u>', tab, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret]]],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, tab]
            ],
            [
                store,
                i64,
                ['i64->ptr', ['sym-addr', "rt_val_empty_str"]],
                0,
                ['+', ['sym-addr', "rt_str_empty"], 2]
            ],
            [
                'let',
                [[tv, val, [call, "rt_intern_buf", ['+', ['-', ['val->i64', [data, "rt_d_sym_t"]], 2], 16], 1]]],
                [store, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0, tv]
            ],
            ['call-void', "xa_init_program"],
            ['call-void', "rt_freeze_const_globals"]
        ],
        [
            routine,
            "rt_lib_ensure_init_locked",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, -1]],
                [
                    portable,
                    [
                        'let',
                        [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                        ['if', ['==', st, 1], [ret, 0]],
                        ['if', ['!=', st, 0], [ret, -1]]
                    ],
                    ['call-void', "rt_pal_init_fsgsbase"],
                    [
                        'let',
                        [[frc, i64, [call, "rt_pal_futex_table_init"]]],
                        [
                            'if',
                            ['!=', frc, 0],
                            [
                                progn,
                                [
                                    'call-void',
                                    "rt_lib_set_init_err",
                                    ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                                ],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -1],
                                [ret, -1]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[itc, i64, [call, "rt_lib_alloc_tc_raw", 1]]],
                        [
                            'if',
                            ['==', itc, 0],
                            [
                                progn,
                                ['call-void', "rt_pal_futex_table_destroy"],
                                [
                                    'call-void',
                                    "rt_lib_set_init_err",
                                    ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                                ],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -1],
                                [ret, -1]
                            ]
                        ],
                        [
                            'let',
                            [[irc, i64, [call, "rt_lib_run_init_on_tc", itc]]],
                            [
                                'if',
                                ['!=', irc, 0],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['!=', [zext, i64, [load, i8, ['i64->ptr', ['+', itc, 65536]], 0]], 0],
                                        ['call-void', "rt_lib_set_init_err", ['+', itc, 65536]],
                                        [
                                            'call-void',
                                            "rt_lib_set_init_err",
                                            ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                                        ]
                                    ],
                                    ['call-void', "rt_lib_tc_free", itc],
                                    [
                                        'let',
                                        [[sb, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                                        [
                                            'if',
                                            ['!=', sb, 0],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, 0],
                                                ['call-void', "rt_pal_munmap_raw", sb, 131072]
                                            ]
                                        ]
                                    ],
                                    ['call-void', "rt_lib_free_perm_slabs"],
                                    ['call-void', "rt_pal_futex_table_destroy"],
                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -1],
                                    [ret, -1]
                                ]
                            ]
                        ],
                        ['call-void', "rt_lib_tc_free", itc]
                    ],
                    [
                        'let',
                        [
                            [
                                krc,
                                i64,
                                [
                                    'call-ext-raw',
                                    "pthread_key_create",
                                    0,
                                    ['sym-addr', "rt_lib_tc_key"],
                                    ['sym-addr', "rt_lib_tc_destroy"]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', krc, 0],
                            [
                                progn,
                                [
                                    'let',
                                    [[sb, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                                    [
                                        'if',
                                        ['!=', sb, 0],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, 0],
                                            ['call-void', "rt_pal_munmap_raw", sb, 131072]
                                        ]
                                    ]
                                ],
                                ['call-void', "rt_pal_futex_table_destroy"],
                                ['call-void', "rt_lib_free_perm_slabs"],
                                [
                                    'call-void',
                                    "rt_lib_set_init_err",
                                    ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                                ],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -1],
                                [ret, -1]
                            ]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0, 1],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0, 1],
                    [store, i8, ['i64->ptr', ['sym-addr', "rt_lib_init_errbuf"]], 0, [trunc, i8, 0]],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 1],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_init",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['call-void', "rt_lib_lock_acquire"],
            [
                'let',
                [[rc, i64, [call, "rt_lib_ensure_init_locked"]]],
                ['call-void', "rt_lib_lock_release"],
                [ret, rc]
            ]
        ],
        [
            routine,
            "rt_lib_attach_tc",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    portable,
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                        [
                            'let*',
                            [
                                [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                                [tc, i64, ['call-ext-raw', "pthread_getspecific", 0, key]]
                            ],
                            ['if', ['!=', tc, 0], [ret, tc]]
                        ]
                    ],
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        'let',
                        [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                        [
                            'if',
                            ['==', st, 0],
                            [
                                'let',
                                [[irc, i64, [call, "rt_lib_ensure_init_locked"]]],
                                ['if', ['!=', irc, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]]
                            ],
                            [
                                'if',
                                ['!=', st, 1],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', st, -2],
                                        [
                                            'call-void',
                                            "rt_lib_set_init_err",
                                            ['+', ['-', ['val->i64', [data, "rt_d_lib_shutdown_msg"]], 2], 16]
                                        ]
                                    ],
                                    ['call-void', "rt_lib_lock_release"],
                                    [ret, 0]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                            [tc0, i64, ['call-ext-raw', "pthread_getspecific", 0, key]]
                        ],
                        ['if', ['!=', tc0, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, tc0]]],
                        [
                            'let',
                            [[tc, i64, [call, "rt_lib_alloc_tc_raw", 1]]],
                            [
                                'if',
                                ['==', tc, 0],
                                [
                                    progn,
                                    [
                                        'call-void',
                                        "rt_lib_set_init_err",
                                        ['+', ['-', ['val->i64', [data, "rt_d_lib_attach_fail"]], 2], 16]
                                    ],
                                    ['call-void', "rt_lib_lock_release"],
                                    [ret, 0]
                                ]
                            ],
                            [
                                'let',
                                [[src, i64, ['call-ext-raw', "pthread_setspecific", 0, key, tc]]],
                                [
                                    'if',
                                    ['!=', src, 0],
                                    [
                                        progn,
                                        ['call-void', "rt_lib_tc_free", tc],
                                        [
                                            'call-void',
                                            "rt_lib_set_init_err",
                                            ['+', ['-', ['val->i64', [data, "rt_d_lib_attach_fail"]], 2], 16]
                                        ],
                                        ['call-void', "rt_lib_lock_release"],
                                        [ret, 0]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[cp, ptr, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]]]],
                                [store, i64, cp, 0, ['+', [load, i64, cp, 0], 1]]
                            ],
                            ['call-void', "rt_lib_lock_release"],
                            [ret, tc]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_thread_detach",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    portable,
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                        [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]
                    ],
                    [
                        'let*',
                        [
                            [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                            [tc, i64, ['call-ext-raw', "pthread_getspecific", 0, key]]
                        ],
                        ['if', ['==', tc, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0],
                            [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                        ],
                        [
                            'let',
                            [[rc, i64, ['call-ext-raw', "pthread_setspecific", 0, key, 0]]],
                            ['if', ['!=', rc, 0], [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]]
                        ],
                        ['call-void', "rt_lib_lock_release"],
                        ['call-void', "rt_lib_tc_free", tc],
                        ['call-void', "rt_lib_lock_acquire"],
                        [
                            'let*',
                            [[cp, ptr, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]]], [c, i64, [load, i64, cp, 0]]],
                            ['if', ['>', c, 0], [store, i64, cp, 0, ['-', c, 1]]]
                        ],
                        ['call-void', "rt_lib_lock_release"],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_shutdown",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    portable,
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        'let',
                        [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                        ['if', ['==', st, -2], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                        [
                            'if',
                            ['!=', st, 1],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                                ['call-void', "rt_lib_lock_release"],
                                [ret, 0]
                            ]
                        ],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]], 0], 0],
                            [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                        ],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                        [
                            'let',
                            [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                            ['call-ext-raw-void', "pthread_key_delete", 0, key]
                        ],
                        [
                            'let',
                            [[sb, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                            [
                                'if',
                                ['!=', sb, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, 0],
                                    ['call-void', "rt_pal_munmap_raw", sb, 131072]
                                ]
                            ]
                        ],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0, 0],
                        ['call-void', "rt_lib_free_perm_slabs"],
                        ['call-void', "rt_pal_futex_table_destroy"],
                        ['call-void', "rt_lib_lock_release"],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_last_error",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    portable,
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        'let',
                        [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]], [res, i64, 0]],
                        [
                            'if',
                            ['==', st, 0],
                            ['set!', res, 0],
                            [
                                'if',
                                ['!=', st, 1],
                                [
                                    'let',
                                    [[eb, i64, ['sym-addr', "rt_lib_init_errbuf"]]],
                                    ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', eb], 0]], 0], ['set!', res, eb]]
                                ],
                                [
                                    'let*',
                                    [
                                        [key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]],
                                        [tc, i64, ['call-ext-raw', "pthread_getspecific", 0, key]]
                                    ],
                                    [
                                        'if',
                                        ['==', tc, 0],
                                        [
                                            'let',
                                            [[eb, i64, ['sym-addr', "rt_lib_init_errbuf"]]],
                                            ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', eb], 0]], 0], ['set!', res, eb]]
                                        ],
                                        ['if', ['!=', [load, i64, ['i64->ptr', ['+', tc, 70048]], 0], 0], ['set!', res, ['+', tc, 65536]]]
                                    ]
                                ]
                            ]
                        ],
                        ['call-void', "rt_lib_lock_release"],
                        [ret, res]
                    ]
                ]
            ]
        ]
    ].

%% Return the complete list of Alien-S v2 PAL, FFI, and --lib lifecycle runtime routines.
xa_air_rt_pal_routines() ->
    xa_air_rt_pal_concat(
        [
            xa_air_rt_pal_core_routines(),
            xa_air_rt_pal_fs_routines(),
            xa_air_rt_pal_sync_net_routines(),
            xa_air_rt_pal_compat_routines(),
            xa_air_rt_pal_ffi_routines(),
            xa_air_rt_pal_lib_routines()
        ]
    ).

%% Alien semantics helpers

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

