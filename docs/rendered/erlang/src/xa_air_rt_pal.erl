% [Alien pure view (erlang) | 19 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_pal_open_flag_bit/1, xa_air_rt_pal_zeros/2, xa_air_rt_pal_concat_rev/2, xa_air_rt_pal_concat/1, xa_air_rt_pal_data/0, xa_air_rt_pal_ext_names_loop/2, xa_air_rt_pal_str_in_p/2, xa_air_rt_pal_import_names/0, xa_air_rt_pal_core_routines/0, xa_air_rt_pal_fs_routines/0, xa_air_rt_pal_sync_net_routines/0, xa_air_rt_pal_compat_routines/0, xa_air_rt_pal_ffi_routines/0, xa_air_rt_pal_lib_routines/0, xa_air_rt_pal_a64_pthread_tramp_ir/0, xa_air_rt_pal_x64_pthread_tramp_ir/0, xa_air_rt_pal_drop_fallback_tramp/2, xa_air_rt_pal_ffi_scan_routines/0, xa_air_rt_pal_routines/0]).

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
                                            false -> case (Name =:= "excl") of
                                                true -> 512;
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

%% Return static AIR data declarations for tracked perm slabs, --lib lifecycle and library-thread state, the Darwin
%% futex table, and FFI errors. Static zero-libc ELF builds never reference (or emit) the non-string PAL globals.
xa_air_rt_pal_data() ->
    [
        [data, "rt_perm_chunk_head", "raw", 0],
        [data, "rt_lib_lifecycle_lock", "raw", 0],
        [data, "rt_lib_init_state", "raw", 0],
        [data, "rt_lib_err_active", "raw", 0],
        [data, "rt_lib_init_owner", "raw", 0],
        [data, "rt_lib_tc_count", "raw", 0],
        [data, "rt_lib_tc_key", "raw", 0],
        [data, "rt_lib_thr_live", "raw", 0],
        [data, "rt_lib_stopping", "raw", 0],
        [data, "rt_pool_stop", "raw", 0],
        [data, "rt_lib_orphan_msgs", "raw", 0],
        [data, "rt_has_fsgsbase", "raw", 0],
        [data, "rt_lib_pool_thr", "bytes", xa_air_rt_pal_zeros(128, nil)],
        [data, "rt_lib_init_errbuf", "bytes", xa_air_rt_pal_zeros(256, nil)],
        [data, "rt_pal_futex_table", "bytes", xa_air_rt_pal_zeros(8192, nil)],
        [data, "rt_d_sym_t", "string", "t"],
        [data, "rt_d_ffi_generic_err", "string", "Alien runtime error"],
        [data, "rt_d_ffi_null_ptr", "string", "FFI: null pointer\n"],
        [data, "rt_d_ffi_int_ovf", "string", "FFI: integer out of range\n"],
        [data, "rt_d_ffi_cstr_nul", "string", "FFI: string contains interior NUL byte\n"],
        [data, "rt_d_ffi_cstr_term", "string", "FFI: unterminated C string\n"],
        [data, "rt_d_ffi_oob", "string", "FFI: length or capacity out of bounds\n"],
        [data, "rt_d_ffi_not_u8v_or_str", "string", "FFI: expected u8-vec or str\n"],
        [data, "rt_d_ffi_ptr_ovf", "string", "FFI: pointer arithmetic overflow\n"],
        [data, "rt_d_lib_init_fail", "string", "alien_lib_init: initialization failed"],
        [
            data,
            "rt_d_lib_init_reent",
            "string",
            "alien_lib_init: re-entrant call during library initialization"
        ],
        [data, "rt_d_lib_attach_fail", "string", "alien_lib: thread TC attach failed"],
        [data, "rt_d_lib_stopping_msg", "string", "alien_lib: library is shutting down"],
        [data, "rt_d_lib_shutdown_msg", "string", "alien_lib: library has been shut down"]
    ].

%% Collect every C symbol named by a call-ext form inside one PAL form tree (explicit worklist, zero recursion).
%% Untyped forms carry the symbol at index 1, the `-ty` variants at index 2 after the return type.
xa_air_rt_pal_ext_names_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            F = al_car(Stk),
            Rest = al_cdr(Stk),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true -> Hd = al_str(al_car(F)),
                ExtP = ((al_len(Hd) >= 8) andalso (al_sub(Hd, 0, 8) =:= "call-ext") andalso al_pairp(al_cdr(F))),
                Nm = case (not al_truthy(ExtP)) of
                    true -> nil;
                    false -> case is_list(al_nth(1, F)) of
                        true -> al_nth(1, F);
                        false -> case (al_pairp(al_cdr(al_cdr(F))) andalso is_list(al_nth(2, F))) of
                            true -> al_nth(2, F);
                            false -> nil
                        end
                    end
                end,
                Acc2 = case (is_list(Nm) andalso al_null(xa_air_rt_pal_str_in_p(Nm, Acc))) of
                    true -> al_cons(Nm, Acc);
                    false -> Acc
                end,
                xa_air_rt_pal_ext_names_loop(xa_rev_prepend(al_cdr(F), Rest), Acc2);
                false -> case (is_list(F) andalso F =/= []) of
                    true -> xa_air_rt_pal_ext_names_loop(xa_rev_prepend(F, Rest), Acc);
                    false -> xa_air_rt_pal_ext_names_loop(Rest, Acc)
                end
            end
    end.

%% Test whether string s occurs in the string list xs.
xa_air_rt_pal_str_in_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (S =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_rt_pal_str_in_p(S, al_cdr(Xs))
        end
    end.

%% Return the deduplicated libc/libSystem symbols the runtime itself imports (every PAL call-ext target): the
%% complete set of legitimate non-user external references of a relocatable object, also reserved from export-c.
xa_air_rt_pal_import_names() ->
    xa_air_rt_pal_ext_names_loop(xa_air_rt_pal_routines(), nil).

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
                        ['if', ['!=', ['and', pal_flags, 256], 0], ['set!', out, ['or', out, 1048576]]],
                        ['if', ['!=', ['and', pal_flags, 512], 0], ['set!', out, ['or', out, 2048]]]
                    ],
                    [
                        aarch64,
                        ['if', ['!=', ['and', pal_flags, 4], 0], ['set!', out, ['or', out, 64]]],
                        ['if', ['!=', ['and', pal_flags, 8], 0], ['set!', out, ['or', out, 512]]],
                        ['if', ['!=', ['and', pal_flags, 16], 0], ['set!', out, ['or', out, 1024]]],
                        ['if', ['!=', ['and', pal_flags, 32], 0], ['set!', out, ['or', out, 2048]]],
                        ['if', ['!=', ['and', pal_flags, 64], 0], ['set!', out, ['or', out, 524288]]],
                        ['if', ['!=', ['and', pal_flags, 128], 0], ['set!', out, ['or', out, 32768]]],
                        ['if', ['!=', ['and', pal_flags, 256], 0], ['set!', out, ['or', out, 16384]]],
                        ['if', ['!=', ['and', pal_flags, 512], 0], ['set!', out, ['or', out, 128]]]
                    ],
                    [
                        portable,
                        ['if', ['!=', ['and', pal_flags, 4], 0], ['set!', out, ['or', out, 64]]],
                        ['if', ['!=', ['and', pal_flags, 8], 0], ['set!', out, ['or', out, 512]]],
                        ['if', ['!=', ['and', pal_flags, 16], 0], ['set!', out, ['or', out, 1024]]],
                        ['if', ['!=', ['and', pal_flags, 32], 0], ['set!', out, ['or', out, 2048]]],
                        ['if', ['!=', ['and', pal_flags, 64], 0], ['set!', out, ['or', out, 524288]]],
                        ['if', ['!=', ['and', pal_flags, 128], 0], ['set!', out, ['or', out, 131072]]],
                        ['if', ['!=', ['and', pal_flags, 256], 0], ['set!', out, ['or', out, 65536]]],
                        ['if', ['!=', ['and', pal_flags, 512], 0], ['set!', out, ['or', out, 128]]]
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
                    ['if', ['<=', e, 0], [ret, 22]],
                    ['if', ['==', e, 11], [ret, 35]],
                    ['if', ['<', e, 35], [ret, e]],
                    ['if', ['==', e, 35], [ret, 11]],
                    ['if', ['==', e, 36], [ret, 115]],
                    ['if', ['==', e, 37], [ret, 114]],
                    ['if', ['==', e, 38], [ret, 88]],
                    ['if', ['==', e, 39], [ret, 89]],
                    ['if', ['==', e, 40], [ret, 90]],
                    ['if', ['==', e, 41], [ret, 91]],
                    ['if', ['==', e, 42], [ret, 92]],
                    ['if', ['==', e, 43], [ret, 93]],
                    ['if', ['==', e, 44], [ret, 94]],
                    ['if', ['==', e, 45], [ret, 95]],
                    ['if', ['==', e, 47], [ret, 97]],
                    ['if', ['==', e, 48], [ret, 98]],
                    ['if', ['==', e, 49], [ret, 99]],
                    ['if', ['==', e, 50], [ret, 100]],
                    ['if', ['==', e, 51], [ret, 101]],
                    ['if', ['==', e, 52], [ret, 102]],
                    ['if', ['==', e, 53], [ret, 103]],
                    ['if', ['==', e, 54], [ret, 104]],
                    ['if', ['==', e, 55], [ret, 105]],
                    ['if', ['==', e, 56], [ret, 106]],
                    ['if', ['==', e, 57], [ret, 107]],
                    ['if', ['==', e, 58], [ret, 108]],
                    ['if', ['==', e, 59], [ret, 109]],
                    ['if', ['==', e, 60], [ret, 110]],
                    ['if', ['==', e, 61], [ret, 111]],
                    ['if', ['==', e, 62], [ret, 40]],
                    ['if', ['==', e, 63], [ret, 36]],
                    ['if', ['==', e, 64], [ret, 112]],
                    ['if', ['==', e, 65], [ret, 113]],
                    ['if', ['==', e, 66], [ret, 39]],
                    ['if', ['==', e, 69], [ret, 122]],
                    ['if', ['==', e, 70], [ret, 116]],
                    ['if', ['==', e, 77], [ret, 37]],
                    ['if', ['==', e, 78], [ret, 38]],
                    ['if', ['==', e, 84], [ret, 75]],
                    ['if', ['==', e, 89], [ret, 125]],
                    ['if', ['==', e, 90], [ret, 43]],
                    ['if', ['==', e, 91], [ret, 42]],
                    ['if', ['==', e, 92], [ret, 84]],
                    ['if', ['==', e, 94], [ret, 74]],
                    ['if', ['==', e, 96], [ret, 61]],
                    ['if', ['==', e, 100], [ret, 71]],
                    ['if', ['==', e, 101], [ret, 62]],
                    ['if', ['==', e, 102], [ret, 95]],
                    [ret, 5]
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
                [
                    android,
                    [
                        'let',
                        [[ep, i64, ['call-ext-raw', "__errno", 0]]],
                        ['if', ['==', ep, 0], [ret, -22]],
                        [
                            'let',
                            [[e, i64, [sext, i64, [load, i32, ['i64->ptr', ep], 0]]]],
                            [ret, ['-', 0, ['if', ['<=', e, 0], 22, e]]]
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
                [
                    android,
                    [
                        'let',
                        [[ep, i64, ['call-ext-raw', "__errno", 0]]],
                        ['if', ['==', ep, 0], [ret, -22]],
                        [
                            'let',
                            [[e, i64, [sext, i64, [load, i32, ['i64->ptr', ep], 0]]]],
                            [ret, ['-', 0, ['if', ['<=', e, 0], 22, e]]]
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "munmap", 0, addr, sz]]]]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "munmap", 0, addr, sz]]]]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "mprotect", 0, addr, sz, prot]]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, mprotect, addr, sz, prot]]]
            ]
        ],
        [
            routine,
            "rt_pal_madvise",
            [[addr, i64], [sz, i64], [advice, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [impl, [apple, [ret, 0]], [windows, [ret, 0]], [portable, [ret, [sys, madvise, addr, sz, advice]]]]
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
                ['ios-sim', [ret]],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_pal_jit_alloc",
            [[sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    darwin,
                    [
                        'let',
                        [[m, i64, ['call-ext-raw', "mmap", 0, 0, sz, 7, 6146, -1, 0]]],
                        ['if', ['==', m, -1], [tailcall, "rt_pal_neg_errno"]],
                        [ret, m]
                    ]
                ],
                [ios, [ret, -38]],
                ['ios-sim', [ret, -38]],
                [portable, [ret, [sys, mmap, 0, sz, 7, 34, -1, 0]]]
            ]
        ],
        [
            routine,
            "rt_pal_jit_write_protect",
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
                ['ios-sim', [ret]],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_pal_jit_icache_invalidate",
            [[addr, i64], [sz, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [darwin, ['call-ext-raw-void', "sys_icache_invalidate", 0, addr, sz]],
                [ios, [ret]],
                ['ios-sim', [ret]],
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
                            [[fd, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "open", 2, path, os_fl, mode]]]]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "close", 0, fd]]]]],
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
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "lstat", 0, path, sb_i]]],
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "stat", 0, path, sb_i]]]
                                ]
                            ]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let*',
                            [
                                [sbp, ptr, ['i64->ptr', sb_i]],
                                [out, ptr, ['i64->ptr', out_i]],
                                [sdev, i64, [zext, i64, [load, i32, sbp, 0]]]
                            ],
                            [store, i32, out, 0, [zext, i32, [load, i16, sbp, 4]]],
                            [store, i32, out, 4, [trunc, i32, 0]],
                            [store, i64, out, 8, [load, i64, sbp, 96]],
                            [store, i64, out, 16, [load, i64, sbp, 48]],
                            [store, i64, out, 24, [load, i64, sbp, 56]],
                            [store, i64, out, 32, [load, i64, sbp, 8]],
                            [store, i64, out, 40, ['or', [shl, ['and', [shr, sdev, 24], 255], 32], ['and', sdev, 16777215]]],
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
                            [store, i64, out, 32, [load, i64, tmp, 24]],
                            [store, i64, out, 40, [load, i64, tmp, 32]],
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
                        [
                            [sb_i, i64, ['ptr->i64', [alloca, 160]]],
                            [rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "fstat", 0, fd, sb_i]]]]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let*',
                            [
                                [sbp, ptr, ['i64->ptr', sb_i]],
                                [out, ptr, ['i64->ptr', out_i]],
                                [sdev, i64, [zext, i64, [load, i32, sbp, 0]]]
                            ],
                            [store, i32, out, 0, [zext, i32, [load, i16, sbp, 4]]],
                            [store, i32, out, 4, [trunc, i32, 0]],
                            [store, i64, out, 8, [load, i64, sbp, 96]],
                            [store, i64, out, 16, [load, i64, sbp, 48]],
                            [store, i64, out, 24, [load, i64, sbp, 56]],
                            [store, i64, out, 32, [load, i64, sbp, 8]],
                            [store, i64, out, 40, ['or', [shl, ['and', [shr, sdev, 24], 255], 32], ['and', sdev, 16777215]]],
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
                            [store, i64, out, 32, [load, i64, tmp, 24]],
                            [store, i64, out, 40, [load, i64, tmp, 32]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "mkdir", 0, path, mode]]]]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "unlink", 0, path]]]]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "rename", 0, src, dst]]]]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "chmod", 0, path, mode]]]]],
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
                        [[fl, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 3]]]]],
                        ['if', ['<', fl, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let*',
                            [
                                [nfl, i64, ['if', ['!=', on, 0], ['or', fl, 4], ['and', fl, -5]]],
                                [rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 4, nfl]]]]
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 2, 1]]]]],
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
                        [
                            [ts_i, i64, ['ptr->i64', [alloca, 16]]],
                            [rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "clock_gettime", 0, 6, ts_i]]]]
                        ],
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
                            [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "nanosleep", 0, ts_i, 0]]]]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pipe", 0, fds_ptr]]]]],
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
                            [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "_NSGetExecutablePath", 0, buf, sz_i]]]]],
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
                ['ios-sim', [ret, -38]],
                [portable, [ret, -38]]
            ]
        ],
        [
            routine,
            "rt_pal_dir_list",
            [[path_cstr, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[dirp, i64, ['call-ext-raw', "opendir", 0, path_cstr]]],
                        ['if', ['==', dirp, 0], [ret, [nil]]],
                        [
                            'let',
                            [[buf, i64, [sys, mmap, 0, 65536, 3, 34, -1, 0]], [cap, i64, 65536], [used, i64, 0], [oom, i64, 0]],
                            [
                                'if',
                                ['or', ['<=', buf, 0], ['u>', buf, -4096]],
                                [progn, ['call-ext-raw-void', "closedir", 0, dirp], ['call-void', "rt_gc_oom"], [ret, [nil]]]
                            ],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let',
                                    [[ent, i64, ['call-ext-raw', "readdir", 0, dirp]]],
                                    ['if', ['==', ent, 0], [break]],
                                    [
                                        'let*',
                                        [
                                            [namlen, i64, [zext, i64, [load, i16, ['i64->ptr', ent], 18]]],
                                            [name_p, i64, ['+', ent, 21]],
                                            [skip, i64, 0]
                                        ],
                                        [
                                            'if',
                                            ['==', namlen, 1],
                                            ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', name_p], 0]], 46], ['set!', skip, 1]]
                                        ],
                                        [
                                            'if',
                                            ['==', namlen, 2],
                                            [
                                                'if',
                                                [
                                                    'and',
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', name_p], 0]], 46],
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', name_p], 1]], 46]
                                                ],
                                                ['set!', skip, 1]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', skip, 0],
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    ['u>', ['+', ['+', used, namlen], 2], cap],
                                                    [
                                                        'let',
                                                        [[nb, i64, [sys, mmap, 0, [shl, cap, 1], 3, 34, -1, 0]]],
                                                        ['if', ['or', ['<=', nb, 0], ['u>', nb, -4096]], [progn, ['set!', oom, 1], [break]]],
                                                        [memcpy, ['i64->ptr', nb], ['i64->ptr', buf], used],
                                                        ['sys-void', munmap, buf, cap],
                                                        ['set!', buf, nb],
                                                        ['set!', cap, [shl, cap, 1]]
                                                    ]
                                                ],
                                                [store, i16, ['i64->ptr', ['+', buf, used]], 0, [trunc, i16, namlen]],
                                                [
                                                    'if',
                                                    ['>', namlen, 0],
                                                    [memcpy, ['i64->ptr', ['+', ['+', buf, used], 2]], ['i64->ptr', name_p], namlen]
                                                ],
                                                ['set!', used, ['+', ['+', used, namlen], 2]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['call-ext-raw-void', "closedir", 0, dirp],
                            [
                                'if',
                                ['!=', oom, 0],
                                [progn, ['sys-void', munmap, buf, cap], ['call-void', "rt_gc_oom"], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[tc, i64, ['tc-load', base]], [acc, val, [nil]], [off, i64, 0]],
                                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, buf],
                                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, cap],
                                [
                                    while,
                                    ['<', off, used],
                                    [
                                        'let*',
                                        [
                                            [nl, i64, [zext, i64, [load, i16, ['i64->ptr', ['+', buf, off]], 0]]],
                                            [s, val, [call, "rt_str_alloc", nl]],
                                            [dst, i64, ['+', ['-', ['val->i64', s], 2], 16]]
                                        ],
                                        ['if', ['>', nl, 0], [memcpy, ['i64->ptr', dst], ['i64->ptr', ['+', ['+', buf, off], 2]], nl]],
                                        ['set!', acc, [call, "rt_b_cons", s, acc]],
                                        ['set!', off, ['+', ['+', off, nl], 2]]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                ['sys-void', munmap, buf, cap],
                                [ret, acc]
                            ]
                        ]
                    ]
                ],
                [portable, [ret, [nil]]]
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
                        [
                            [
                                rc,
                                i64,
                                [
                                    sext,
                                    i64,
                                    [trunc, i32, ['call-ext-raw', "posix_spawn", 0, pid_out, path, file_actions, attrp, argv, envp]]
                                ]
                            ]
                        ],
                        ['if', ['!=', rc, 0], [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc]]]],
                        [ret, 0]
                    ]
                ],
                [ios, [ret, -38]],
                ['ios-sim', [ret, -38]],
                [portable, [ret, -38]]
            ]
        ],
        [
            routine,
            "rt_pal_spawn_exec",
            [[path, i64], [argv, i64], [envp, i64], [in_fd, i64], [out_fd, i64], [err_fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    darwin,
                    [
                        'let*',
                        [
                            [attr_i, i64, ['ptr->i64', [alloca, 8]]],
                            [fa_i, i64, ['ptr->i64', [alloca, 8]]],
                            [sigset_i, i64, ['ptr->i64', [alloca, 8]]],
                            [pid_i, i64, ['ptr->i64', [alloca, 8]]],
                            [rc1, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "posix_spawnattr_init", 0, attr_i]]]]
                        ],
                        ['if', ['!=', rc1, 0], [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc1]]]],
                        ['call-ext-raw-void', "posix_spawnattr_setflags", 0, attr_i, 16388],
                        [store, i32, ['i64->ptr', sigset_i], 0, [trunc, i32, 16781312]],
                        ['call-ext-raw-void', "posix_spawnattr_setsigdefault", 0, attr_i, sigset_i],
                        [
                            'let',
                            [[rc2, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "posix_spawn_file_actions_init", 0, fa_i]]]]],
                            [
                                'if',
                                ['!=', rc2, 0],
                                [
                                    progn,
                                    ['call-ext-raw-void', "posix_spawnattr_destroy", 0, attr_i],
                                    [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc2]]]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['>=', in_fd, 0], ['!=', in_fd, 0]],
                                ['call-ext-raw-void', "posix_spawn_file_actions_adddup2", 0, fa_i, in_fd, 0],
                                ['call-ext-raw-void', "posix_spawn_file_actions_addinherit_np", 0, fa_i, 0]
                            ],
                            [
                                'if',
                                ['and', ['>=', out_fd, 0], ['!=', out_fd, 1]],
                                ['call-ext-raw-void', "posix_spawn_file_actions_adddup2", 0, fa_i, out_fd, 1],
                                ['call-ext-raw-void', "posix_spawn_file_actions_addinherit_np", 0, fa_i, 1]
                            ],
                            [
                                'if',
                                ['and', ['>=', err_fd, 0], ['!=', err_fd, 2]],
                                ['call-ext-raw-void', "posix_spawn_file_actions_adddup2", 0, fa_i, err_fd, 2],
                                ['call-ext-raw-void', "posix_spawn_file_actions_addinherit_np", 0, fa_i, 2]
                            ],
                            [store, i32, ['i64->ptr', pid_i], 0, [trunc, i32, 0]],
                            [
                                'let',
                                [
                                    [
                                        rc3,
                                        i64,
                                        [
                                            sext,
                                            i64,
                                            [
                                                trunc,
                                                i32,
                                                [
                                                    'call-ext-raw',
                                                    "posix_spawn",
                                                    0,
                                                    pid_i,
                                                    path,
                                                    fa_i,
                                                    attr_i,
                                                    argv,
                                                    ['if', ['!=', envp, 0], envp, [load, i64, ['i64->ptr', ['call-ext-raw', "_NSGetEnviron", 0]], 0]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['call-ext-raw-void', "posix_spawn_file_actions_destroy", 0, fa_i],
                                ['call-ext-raw-void', "posix_spawnattr_destroy", 0, attr_i],
                                ['if', ['!=', rc3, 0], [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc3]]]],
                                [ret, [sext, i64, [load, i32, ['i64->ptr', pid_i], 0]]]
                            ]
                        ]
                    ]
                ],
                [ios, [ret, -38]],
                ['ios-sim', [ret, -38]],
                [portable, [ret, -38]]
            ]
        ],
        [
            routine,
            "rt_pal_spawn_exec_search",
            [[cmd, i64], [argv, i64], [envp, i64], [in_fd, i64], [out_fd, i64], [err_fd, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    darwin,
                    [
                        'let',
                        [
                            [clen, i64, 0],
                            [has_slash, i64, 0],
                            [pid, i64, -2],
                            [k, i64, 0],
                            [pbuf, i64, ['ptr->i64', [alloca, 512]]],
                            [st_buf, i64, ['ptr->i64', [alloca, 160]]]
                        ],
                        [
                            while,
                            ['<', clen, 4096],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, ['i64->ptr', cmd], clen]]]],
                                ['if', ['==', c, 0], [break]],
                                ['if', ['==', c, 47], ['set!', has_slash, 1]]
                            ],
                            ['set!', clen, ['+', clen, 1]]
                        ],
                        ['if', ['==', clen, 0], [ret, -2]],
                        [
                            'if',
                            ['!=', has_slash, 0],
                            [tailcall, "rt_pal_spawn_exec", cmd, argv, envp, in_fd, out_fd, err_fd]
                        ],
                        ['if', ['>=', clen, 480], [ret, -36]],
                        [
                            while,
                            ['<', k, 3],
                            [
                                'let*',
                                [
                                    [
                                        pv,
                                        val,
                                        [
                                            'if',
                                            ['==', k, 0],
                                            [data, "rt_d_w1s_usrbin"],
                                            ['if', ['==', k, 1], [data, "rt_d_w1s_bin"], [data, "rt_d_w1s_usrlocbin"]]
                                        ]
                                    ],
                                    [po, i64, ['-', ['val->i64', pv], 2]],
                                    [pl, i64, [load, i64, ['i64->ptr', po], 8]]
                                ],
                                [memcpy, ['i64->ptr', pbuf], ['i64->ptr', ['+', po, 16]], pl],
                                [memcpy, ['i64->ptr', ['+', pbuf, pl]], ['i64->ptr', cmd], ['+', clen, 1]],
                                [
                                    'if',
                                    ['==', [sext, i64, [trunc, i32, ['call-ext-raw', "stat", 0, pbuf, st_buf]]], 0],
                                    [
                                        progn,
                                        ['set!', pid, [call, "rt_pal_spawn_exec", pbuf, argv, envp, in_fd, out_fd, err_fd]],
                                        [break]
                                    ]
                                ]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ],
                        [ret, pid]
                    ]
                ],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_create", 0, out_tid, 0, fn_ptr, arg]]]]],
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
            "rt_pal_spawn_thread",
            [[entry, i64], [arg, i64], [sbase, i64], [ssz, i64], [tc, i64], [counted, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [static, [tailcall, "rt_clone_thread", entry, arg, ['+', sbase, ['-', ssz, 16]], tc]],
                [
                    linux,
                    [
                        'let*',
                        [
                            [desc, i64, ['+', sbase, ['-', ssz, 64]]],
                            [dp, ptr, ['i64->ptr', desc]],
                            [attr_i, i64, ['ptr->i64', [alloca, 128]]],
                            [hout_i, i64, ['ptr->i64', [alloca, 16]]]
                        ],
                        [store, i64, dp, 0, entry],
                        [store, i64, dp, 8, arg],
                        [store, i64, dp, 16, tc],
                        [store, i64, dp, 24, ['tc-load', 'ffi-host-gs']],
                        [store, i64, ['i64->ptr', hout_i], 0, 0],
                        [
                            'let',
                            [[arc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_attr_init", 0, attr_i]]]]],
                            ['if', ['!=', arc, 0], [ret, ['-', 0, [call, "rt_pal_map_os_errno", arc]]]]
                        ],
                        [
                            'let',
                            [
                                [
                                    src,
                                    i64,
                                    [
                                        sext,
                                        i64,
                                        [
                                            trunc,
                                            i32,
                                            ['call-ext-raw', "pthread_attr_setstack", 0, attr_i, ['+', sbase, 4096], ['-', ssz, 4160]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['!=', src, 0],
                                [
                                    progn,
                                    ['call-ext-raw-void', "pthread_attr_destroy", 0, attr_i],
                                    [ret, ['-', 0, [call, "rt_pal_map_os_errno", src]]]
                                ]
                            ]
                        ],
                        ['if', ['!=', counted, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, 1]],
                        [
                            'let',
                            [
                                [
                                    crc,
                                    i64,
                                    [
                                        sext,
                                        i64,
                                        [
                                            trunc,
                                            i32,
                                            ['call-ext-raw', "pthread_create", 0, hout_i, attr_i, ['sym-addr', "rt_thr_pthread_start"], desc]
                                        ]
                                    ]
                                ]
                            ],
                            ['call-ext-raw-void', "pthread_attr_destroy", 0, attr_i],
                            [
                                'if',
                                ['!=', crc, 0],
                                [
                                    progn,
                                    ['if', ['!=', counted, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, -1]],
                                    [ret, ['-', 0, [call, "rt_pal_map_os_errno", crc]]]
                                ]
                            ],
                            [ret, [load, i64, ['i64->ptr', hout_i], 0]]
                        ]
                    ]
                ],
                [
                    android,
                    [
                        'let*',
                        [
                            [hout_i, i64, ['ptr->i64', [alloca, 16]]],
                            [
                                lib_p,
                                i64,
                                [
                                    'if',
                                    [
                                        'and',
                                        ['!=', counted, 0],
                                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 0]
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            [rc, i64, 0]
                        ],
                        [store, i64, ['i64->ptr', hout_i], 0, 0],
                        ['set!', rc, [call, "rt_pal_thread_spawn_tc_opts", entry, arg, tc, hout_i, lib_p, lib_p]],
                        ['if', ['<', rc, 0], [ret, rc]],
                        [ret, [load, i64, ['i64->ptr', hout_i], 0]]
                    ]
                ],
                [portable, [tailcall, "rt_clone_thread", entry, arg, ['+', sbase, ['-', ssz, 16]], tc]]
            ]
        ],
        [
            routine,
            "rt_pal_thread_handle",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [static, [ret, [sys, gettid]]],
                [linux, [ret, ['call-ext-raw', "pthread_self", 0]]],
                [
                    apple,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 0],
                        [ret, ['or', ['call-ext-raw', "pthread_self", 0], [shl, 1, 63]]]
                    ],
                    [ret, 0]
                ],
                [
                    android,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 0],
                        [ret, ['or', ['call-ext-raw', "pthread_self", 0], [shl, 1, 63]]]
                    ],
                    [ret, 0]
                ],
                [portable, [ret, [sys, gettid]]]
            ]
        ],
        [
            routine,
            "rt_pal_thread_tryjoin",
            [[h, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [static, [ret, 0]],
                [
                    linux,
                    [
                        'if',
                        ['==', [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_tryjoin_np", 0, h, 0]]], 0],
                        [ret, 1]
                    ],
                    [ret, 0]
                ],
                [portable, [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_thread_join",
            [[h, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [linux, ['if', ['!=', h, 0], ['call-ext-raw-void', "pthread_join", 0, h, 0]], [ret]],
                [
                    android,
                    [
                        'if',
                        ['<', h, 0],
                        [progn, ['call-ext-raw-void', "pthread_join", 0, ['and', h, 9223372036854775807], 0], [ret]]
                    ],
                    ['if', ['!=', h, 0], ['call-ext-raw-void', "pthread_join", 0, h, 0]],
                    [ret]
                ],
                [
                    apple,
                    ['if', ['<', h, 0], ['call-ext-raw-void', "pthread_join", 0, ['and', h, 9223372036854775807], 0]],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_pal_pthread_trampoline_prep",
            [[pkt, i64], [out_buf, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [pp, ptr, ['i64->ptr', pkt]],
                            [op, ptr, ['i64->ptr', out_buf]],
                            [entry_fn, i64, [load, i64, pp, 0]],
                            [arg, i64, [load, i64, pp, 8]],
                            [tc, i64, [load, i64, pp, 16]]
                        ],
                        ['call-ext-raw-void', "free", 0, pkt],
                        [store, i64, op, 0, entry_fn],
                        [store, i64, op, 8, arg],
                        [store, i64, op, 16, tc],
                        [store, i64, op, 24, 0],
                        [
                            'let',
                            [[slim, i64, [call, "rt_pal_stack_limit_raw"]]],
                            [store, i64, ['i64->ptr', ['+', tc, 504]], 0, slim]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 70072]], 0, 1],
                        [
                            'if',
                            ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                            [
                                'let',
                                [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                                ['call-ext-raw-void', "pthread_setspecific", 0, key, tc],
                                [store, i64, op, 24, 1]
                            ]
                        ],
                        [ret]
                    ]
                ],
                [
                    android,
                    [
                        'let*',
                        [
                            [pp, ptr, ['i64->ptr', pkt]],
                            [op, ptr, ['i64->ptr', out_buf]],
                            [entry_fn, i64, [load, i64, pp, 0]],
                            [arg, i64, [load, i64, pp, 8]],
                            [tc, i64, [load, i64, pp, 16]]
                        ],
                        ['call-ext-raw-void', "free", 0, pkt],
                        [store, i64, op, 0, entry_fn],
                        [store, i64, op, 8, arg],
                        [store, i64, op, 16, tc],
                        [store, i64, op, 24, 0],
                        [
                            'let',
                            [[slim, i64, [call, "rt_pal_stack_limit_raw"]]],
                            [store, i64, ['i64->ptr', ['+', tc, 504]], 0, slim]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 70072]], 0, 1],
                        [
                            'if',
                            ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                            [
                                'let',
                                [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                                ['call-ext-raw-void', "pthread_setspecific", 0, key, tc],
                                [store, i64, op, 24, 1]
                            ]
                        ],
                        [ret]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_pal_pthread_trampoline_fini",
            [[tls_bound, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    apple,
                    [
                        'if',
                        ['!=', tls_bound, 0],
                        [
                            'let',
                            [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                            ['call-ext-raw-void', "pthread_setspecific", 0, key, 0]
                        ]
                    ],
                    [ret]
                ],
                [
                    android,
                    [
                        'if',
                        ['!=', tls_bound, 0],
                        [
                            'let',
                            [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                            ['call-ext-raw-void', "pthread_setspecific", 0, key, 0]
                        ]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_pal_pthread_trampoline",
            [[pkt, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [apple, ['call-ext-raw-void', "abort", 0], [ret, 0]],
                [android, ['call-ext-raw-void', "abort", 0], [ret, 0]],
                [portable, [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_thread_spawn_tc_opts",
            [[entry_fn, i64], [arg, i64], [tc, i64], [out_tid, i64], [joinable, i64], [counted, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'if',
                        [
                            'or',
                            ['==', entry_fn, ['sym-addr', "rt_pal_pthread_trampoline_prep"]],
                            ['==', entry_fn, ['sym-addr', "rt_pal_pthread_trampoline_fini"]]
                        ],
                        [ret, -22]
                    ],
                    [
                        'let',
                        [[pkt, i64, ['call-ext-raw', "malloc", 0, 32]]],
                        ['if', ['==', pkt, 0], [ret, -12]],
                        [
                            'let',
                            [[pp, ptr, ['i64->ptr', pkt]]],
                            [store, i64, pp, 0, entry_fn],
                            [store, i64, pp, 8, arg],
                            [store, i64, pp, 16, tc],
                            [store, i64, pp, 24, 0]
                        ],
                        [
                            'let*',
                            [
                                [attr_i, i64, ['ptr->i64', [alloca, 64]]],
                                [rc1, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_attr_init", 0, attr_i]]]]
                            ],
                            [
                                'if',
                                ['!=', rc1, 0],
                                [progn, ['call-ext-raw-void', "free", 0, pkt], [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc1]]]]
                            ],
                            ['if', ['==', joinable, 0], ['call-ext-raw-void', "pthread_attr_setdetachstate", 0, attr_i, 2]],
                            [
                                'let',
                                [
                                    [
                                        rc2,
                                        i64,
                                        [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_attr_setstacksize", 0, attr_i, 8388608]]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', rc2, 0],
                                    [
                                        progn,
                                        ['call-ext-raw-void', "pthread_attr_destroy", 0, attr_i],
                                        ['call-ext-raw-void', "free", 0, pkt],
                                        [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc2]]]
                                    ]
                                ],
                                ['if', ['!=', counted, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, 1]],
                                [
                                    'let',
                                    [
                                        [
                                            rc3,
                                            i64,
                                            [
                                                sext,
                                                i64,
                                                [
                                                    trunc,
                                                    i32,
                                                    [
                                                        'call-ext-raw',
                                                        "pthread_create",
                                                        0,
                                                        out_tid,
                                                        attr_i,
                                                        ['sym-addr', "rt_pal_pthread_trampoline"],
                                                        pkt
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['call-ext-raw-void', "pthread_attr_destroy", 0, attr_i],
                                    [
                                        'if',
                                        ['!=', rc3, 0],
                                        [
                                            progn,
                                            ['if', ['!=', counted, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, -1]],
                                            ['call-ext-raw-void', "free", 0, pkt],
                                            [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc3]]]
                                        ]
                                    ],
                                    [ret, 0]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    android,
                    [
                        'if',
                        [
                            'or',
                            ['==', entry_fn, ['sym-addr', "rt_pal_pthread_trampoline_prep"]],
                            ['==', entry_fn, ['sym-addr', "rt_pal_pthread_trampoline_fini"]]
                        ],
                        [ret, -22]
                    ],
                    [
                        'let',
                        [[pkt, i64, ['call-ext-raw', "malloc", 0, 32]]],
                        ['if', ['==', pkt, 0], [ret, -12]],
                        [
                            'let',
                            [[pp, ptr, ['i64->ptr', pkt]]],
                            [store, i64, pp, 0, entry_fn],
                            [store, i64, pp, 8, arg],
                            [store, i64, pp, 16, tc],
                            [store, i64, pp, 24, 0]
                        ],
                        [
                            'let*',
                            [
                                [attr_i, i64, ['ptr->i64', [alloca, 64]]],
                                [rc1, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_attr_init", 0, attr_i]]]]
                            ],
                            [
                                'if',
                                ['!=', rc1, 0],
                                [progn, ['call-ext-raw-void', "free", 0, pkt], [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc1]]]]
                            ],
                            [
                                'if',
                                ['and', ['==', joinable, 0], ['!=', entry_fn, ['sym-addr', "rt_pool_worker_entry"]]],
                                ['call-ext-raw-void', "pthread_attr_setdetachstate", 0, attr_i, 1]
                            ],
                            [
                                'let',
                                [
                                    [
                                        rc2,
                                        i64,
                                        [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_attr_setstacksize", 0, attr_i, 8388608]]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', rc2, 0],
                                    [
                                        progn,
                                        ['call-ext-raw-void', "pthread_attr_destroy", 0, attr_i],
                                        ['call-ext-raw-void', "free", 0, pkt],
                                        [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc2]]]
                                    ]
                                ],
                                ['if', ['!=', counted, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, 1]],
                                [
                                    'let',
                                    [
                                        [
                                            rc3,
                                            i64,
                                            [
                                                sext,
                                                i64,
                                                [
                                                    trunc,
                                                    i32,
                                                    [
                                                        'call-ext-raw',
                                                        "pthread_create",
                                                        0,
                                                        out_tid,
                                                        attr_i,
                                                        ['sym-addr', "rt_pal_pthread_trampoline"],
                                                        pkt
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['call-ext-raw-void', "pthread_attr_destroy", 0, attr_i],
                                    [
                                        'if',
                                        ['!=', rc3, 0],
                                        [
                                            progn,
                                            ['if', ['!=', counted, 0], [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, -1]],
                                            ['call-ext-raw-void', "free", 0, pkt],
                                            [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc3]]]
                                        ]
                                    ],
                                    [ret, 0]
                                ]
                            ]
                        ]
                    ]
                ],
                [portable, [ret, -38]]
            ]
        ],
        [
            routine,
            "rt_pal_thread_spawn_tc",
            [[entry_fn, i64], [arg, i64], [tc, i64], [out_tid, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_pal_thread_spawn_tc_opts", entry_fn, arg, tc, out_tid, 0, 0]
        ],
        [
            routine,
            "rt_pal_thread_spawn_tc_lib",
            [[entry_fn, i64], [arg, i64], [tc, i64], [out_tid, i64], [counted, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 0],
                        [tailcall, "rt_pal_thread_spawn_tc_opts", entry_fn, arg, tc, out_tid, 1, counted]
                    ],
                    [tailcall, "rt_pal_thread_spawn_tc_opts", entry_fn, arg, tc, out_tid, 0, 0]
                ],
                [portable, [ret, -38]]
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
                            ['_rc', i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_threadid_np", 0, 0, tid_i]]]]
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
                            [rc1, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_getattr_np", 0, self, attr_i]]]]
                        ],
                        [
                            'if',
                            ['==', rc1, 0],
                            [
                                'let',
                                [
                                    [
                                        rc2,
                                        i64,
                                        [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_attr_getstack", 0, attr_i, addr_i, sz_i]]]
                                    ]
                                ],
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
                                [
                                    [b, i64, ['+', base, [shl, i, 7]]],
                                    [rc1, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_mutex_init", 0, b, 0]]]]
                                ],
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
                                    [[rc2, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_cond_init", 0, ['+', b, 64], 0]]]]],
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
                            [rc_lk, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_mutex_lock", 0, b]]]]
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
                                ['set!', rc_w, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_cond_wait", 0, ['+', b, 64], b]]]],
                                [
                                    'let*',
                                    [[ts_i, i64, ['ptr->i64', [alloca, 16]]], [ts, ptr, ['i64->ptr', ts_i]]],
                                    [store, i64, ts, 0, [sdiv, timeout_ns, 1000000000]],
                                    [store, i64, ts, 8, [srem, timeout_ns, 1000000000]],
                                    [
                                        'set!',
                                        rc_w,
                                        [
                                            sext,
                                            i64,
                                            [trunc, i32, ['call-ext-raw', "pthread_cond_timedwait_relative_np", 0, ['+', b, 64], b, ts_i]]
                                        ]
                                    ]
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
                            [rc_lk, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_mutex_lock", 0, b]]]]
                        ],
                        ['if', ['!=', rc_lk, 0], [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc_lk]]]],
                        [
                            'let',
                            [[rc_w, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_cond_broadcast", 0, ['+', b, 64]]]]]],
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
                    ['==', b1, 0],
                    [
                        'if',
                        ['or', ['==', b0, 1], ['==', b0, 2]],
                        [
                            progn,
                            [
                                store,
                                i8,
                                ['i64->ptr', dst],
                                0,
                                [trunc, i8, ['if', ['and', ['==', b0, 1], ['>', slen, 106]], 106, slen]]
                            ],
                            [store, i8, ['i64->ptr', dst], 1, [trunc, i8, b0]]
                        ],
                        [
                            'if',
                            ['==', b0, 10],
                            [
                                progn,
                                [store, i8, ['i64->ptr', dst], 0, [trunc, i8, slen]],
                                [store, i8, ['i64->ptr', dst], 1, [trunc, i8, 30]]
                            ]
                        ]
                    ]
                ]
            ],
            [ret, dst]
        ],
        [
            routine,
            "rt_pal_sun_path_too_long",
            [[sa, i64], [slen, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['or', ['==', sa, 0], ['<', slen, 3]], [ret, 0]],
            ['if', ['!=', [zext, i64, [load, i16, ['i64->ptr', sa], 0]], 1], [ret, 0]],
            [
                'let',
                [[n, i64, 0], [lim, i64, ['-', slen, 2]]],
                [
                    while,
                    ['<', n, lim],
                    ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', ['+', sa, 2]], n]], 0], [break]],
                    ['set!', n, ['+', n, 1]]
                ],
                [ret, ['if', ['>', n, 103], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_sockaddr_len_darwin",
            [[sa, i64], [slen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['==', sa, 0], ['<', slen, 2]], [ret, slen]],
            [
                'if',
                ['and', ['==', [zext, i64, [load, i8, ['i64->ptr', sa], 1]], 1], ['>', slen, 106]],
                [ret, 106]
            ],
            [ret, slen]
        ],
        [
            routine,
            "rt_pal_sockaddr_from_darwin",
            [[addr, i64], [addrlen_ptr, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['if', ['==', addr, 0], [ret]],
            [
                'if',
                ['and', ['!=', addrlen_ptr, 0], ['<', [zext, i64, [load, i32, ['i64->ptr', addrlen_ptr], 0]], 2]],
                [ret]
            ],
            [
                'let',
                [[fam, i64, [zext, i64, [load, i8, ['i64->ptr', addr], 1]]]],
                ['if', ['==', fam, 30], ['set!', fam, 10]],
                [store, i16, ['i64->ptr', addr], 0, [trunc, i16, fam]]
            ],
            [ret]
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
                            [ddom, i64, ['if', ['==', domain, 10], 30, domain]],
                            [base_ty, i64, ['and', stype, 255]],
                            [want_nb, b1, ['!=', ['and', stype, 2048], 0]],
                            [want_ce, b1, ['!=', ['and', stype, 524288], 0]],
                            [fd, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "socket", 0, ddom, base_ty, proto]]]]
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
                    ['if', ['!=', [call, "rt_pal_sun_path_too_long", addr, addrlen], 0], [ret, -36]],
                    [
                        'let*',
                        [
                            [sa_i, i64, ['ptr->i64', [alloca, 128]]],
                            [p, i64, [call, "rt_pal_sockaddr_to_darwin", addr, addrlen, sa_i]],
                            [
                                rc,
                                i64,
                                [
                                    sext,
                                    i64,
                                    [trunc, i32, ['call-ext-raw', "bind", 0, fd, p, [call, "rt_pal_sockaddr_len_darwin", p, addrlen]]]
                                ]
                            ]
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "listen", 0, fd, backlog]]]]],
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
                        [[cfd, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "accept", 0, fd, addr, addrlen_ptr]]]]],
                        ['if', ['<', cfd, 0], [tailcall, "rt_pal_neg_errno"]],
                        ['call-void', "rt_pal_sockaddr_from_darwin", addr, addrlen_ptr],
                        ['call-void', "rt_pal_fcntl_cloexec", cfd],
                        ['call-void', "rt_pal_fcntl_nonblock", cfd, ['if', ['!=', ['and', flags, 2048], 0], 1, 0]],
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
                    ['if', ['!=', [call, "rt_pal_sun_path_too_long", addr, addrlen], 0], [ret, -36]],
                    [
                        'let*',
                        [
                            [sa_i, i64, ['ptr->i64', [alloca, 128]]],
                            [p, i64, [call, "rt_pal_sockaddr_to_darwin", addr, addrlen, sa_i]],
                            [
                                rc,
                                i64,
                                [
                                    sext,
                                    i64,
                                    [
                                        trunc,
                                        i32,
                                        ['call-ext-raw', "connect", 0, fd, p, [call, "rt_pal_sockaddr_len_darwin", p, addrlen]]
                                    ]
                                ]
                            ]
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
                    ['if', ['!=', [call, "rt_pal_sun_path_too_long", addr, addrlen], 0], [ret, -36]],
                    [
                        'let*',
                        [
                            [sa_i, i64, ['ptr->i64', [alloca, 128]]],
                            [p, i64, ['if', ['!=', addr, 0], [call, "rt_pal_sockaddr_to_darwin", addr, addrlen, sa_i], 0]],
                            [dfl0, i64, ['and', flags, -16449]],
                            [dfl, i64, ['if', ['!=', ['and', flags, 64], 0], ['or', dfl0, 128], dfl0]],
                            [dlen, i64, ['if', ['!=', p, 0], [call, "rt_pal_sockaddr_len_darwin", p, addrlen], 0]],
                            [rc, i64, ['call-ext-raw', "sendto", 0, fd, buf, n, dfl, p, dlen]]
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
            "rt_pal_sendmsg",
            [[fd, i64], [mh, i64], [flags, i64]],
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
                            [dfl0, i64, ['and', flags, -16449]],
                            [dfl, i64, ['if', ['!=', ['and', flags, 64], 0], ['or', dfl0, 128], dfl0]],
                            [rc, i64, ['call-ext-raw', "sendmsg", 0, fd, mh, dfl]]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, -38]]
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
                        'let*',
                        [
                            [dfl0, i64, ['and', flags, -65]],
                            [dfl, i64, ['if', ['!=', ['and', flags, 64], 0], ['or', dfl0, 128], dfl0]],
                            [rc, i64, ['call-ext-raw', "recvfrom", 0, fd, buf, n, dfl, addr, addrlen_ptr]]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        ['call-void', "rt_pal_sockaddr_from_darwin", addr, addrlen_ptr],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, recvfrom, fd, buf, n, flags, addr, addrlen_ptr]]]
            ]
        ],
        [
            routine,
            "rt_pal_darwin_so_opt",
            [[optname, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['==', optname, 1], [ret, 1]],
            ['if', ['==', optname, 2], [ret, 4]],
            ['if', ['==', optname, 3], [ret, 4104]],
            ['if', ['==', optname, 4], [ret, 4103]],
            ['if', ['==', optname, 5], [ret, 16]],
            ['if', ['==', optname, 6], [ret, 32]],
            ['if', ['==', optname, 7], [ret, 4097]],
            ['if', ['==', optname, 8], [ret, 4098]],
            ['if', ['==', optname, 9], [ret, 8]],
            ['if', ['==', optname, 10], [ret, 256]],
            ['if', ['==', optname, 13], [ret, 4224]],
            ['if', ['==', optname, 15], [ret, 512]],
            ['if', ['==', optname, 18], [ret, 4100]],
            ['if', ['==', optname, 19], [ret, 4099]],
            ['if', ['==', optname, 20], [ret, 4102]],
            ['if', ['==', optname, 21], [ret, 4101]],
            [ret, -1]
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
                        [
                            [dlvl, i64, ['if', ['==', level, 1], 65535, level]],
                            [dopt, i64, ['if', ['==', level, 1], [call, "rt_pal_darwin_so_opt", optname], optname]]
                        ],
                        ['if', ['<', dopt, 0], [ret, -92]],
                        ['if', ['and', ['==', level, 41], ['==', optname, 26]], ['set!', dopt, 27]],
                        [
                            'let',
                            [
                                [
                                    rc,
                                    i64,
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "setsockopt", 0, fd, dlvl, dopt, optval, optlen]]]
                                ]
                            ],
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
                        [
                            [dlvl, i64, ['if', ['==', level, 1], 65535, level]],
                            [dopt, i64, ['if', ['==', level, 1], [call, "rt_pal_darwin_so_opt", optname], optname]]
                        ],
                        ['if', ['<', dopt, 0], [ret, -92]],
                        ['if', ['and', ['==', level, 41], ['==', optname, 26]], ['set!', dopt, 27]],
                        [
                            'let',
                            [
                                [
                                    rc,
                                    i64,
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "getsockopt", 0, fd, dlvl, dopt, optval, optlen_ptr]]]
                                ]
                            ],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "getsockname", 0, fd, addr, addrlen_ptr]]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        ['call-void', "rt_pal_sockaddr_from_darwin", addr, addrlen_ptr],
                        [ret, 0]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "getsockname", 0, fd, addr, addrlen_ptr]]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "shutdown", 0, fd, how]]]]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "poll", 0, fds, nfds, timeout_ms]]]]],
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
                        [[dfl, i64, ['if', ['!=', ['and', flags, 1], 0], 1, 2]]],
                        ['if', ['!=', ['and', flags, 16], 0], ['set!', dfl, ['or', dfl, 16]]],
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
                        ['if', ['!=', ['and', lfl, 128], 0], ['set!', pfl, ['or', pfl, 512]]],
                        ['if', ['!=', ['and', lfl, 512], 0], ['set!', pfl, ['or', pfl, 8]]],
                        ['if', ['!=', ['and', lfl, 1024], 0], ['set!', pfl, ['or', pfl, 16]]],
                        ['if', ['!=', ['and', lfl, 2048], 0], ['set!', pfl, ['or', pfl, 32]]],
                        ['if', ['!=', ['and', lfl, 524288], 0], ['set!', pfl, ['or', pfl, 64]]],
                        ['if', ['!=', ['and', lfl, 32768], 0], ['set!', pfl, ['or', pfl, 128]]],
                        ['if', ['!=', ['and', lfl, 16384], 0], ['set!', pfl, ['or', pfl, 256]]],
                        [
                            'let*',
                            [
                                [dfd, i64, ['if', ['==', dirfd, -100], -2, dirfd]],
                                [os_fl, i64, [call, "rt_pal_map_open_flags", pfl]],
                                [fd, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "openat", 3, dfd, path, os_fl, mode]]]]
                            ],
                            ['if', ['<', fd, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, fd]
                        ]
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
                            [rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "clock_gettime", 0, dclk, ts_i]]]]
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "nanosleep", 0, req, 'rem']]]]],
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
                    ['or', ['==', cmd, 0], ['==', cmd, 9]],
                    [
                        'if',
                        ['==', ts_i, 0],
                        [tailcall, "rt_pal_futex_wait", addr, val, -1],
                        [
                            'let*',
                            [[tp, ptr, ['i64->ptr', ts_i]], [sec, i64, [load, i64, tp, 0]], [nsec, i64, [load, i64, tp, 8]]],
                            ['if', ['or', ['<', sec, 0], ['<', nsec, 0], ['>=', nsec, 1000000000]], [ret, -22]],
                            [
                                'let',
                                [
                                    [
                                        ns,
                                        i64,
                                        [
                                            'if',
                                            ['or', ['>', sec, 9223372036], ['and', ['==', sec, 9223372036], ['>', nsec, 854775807]]],
                                            9223372036854775807,
                                            ['+', ['*', sec, 1000000000], nsec]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', cmd, 9],
                                    [
                                        'let*',
                                        [
                                            [now_ts, i64, ['ptr->i64', [alloca, 16]]],
                                            [crc, i64, [call, "rt_pal_sys_clock_gettime", ['if', ['!=', ['and', op, 256], 0], 0, 1], now_ts]]
                                        ],
                                        ['if', ['<', crc, 0], [ret, crc]],
                                        [
                                            'let',
                                            [
                                                [
                                                    now,
                                                    i64,
                                                    ['+', ['*', [load, i64, ['i64->ptr', now_ts], 0], 1000000000], [load, i64, ['i64->ptr', now_ts], 8]]
                                                ]
                                            ],
                                            ['set!', ns, ['if', ['>', ns, now], ['-', ns, now], 0]]
                                        ]
                                    ]
                                ],
                                [tailcall, "rt_pal_futex_wait", addr, val, ns]
                            ]
                        ]
                    ]
                ],
                ['if', ['or', ['==', cmd, 1], ['==', cmd, 10]], [tailcall, "rt_pal_futex_wake", addr, val]],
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
                    [
                        'let',
                        [[dcmd, i64, ['if', ['==', cmd, 1030], 67, ['if', ['or', ['==', cmd, 0], ['==', cmd, 1]], cmd, -1]]]],
                        [
                            'if',
                            ['>=', dcmd, 0],
                            [
                                'let',
                                [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, dcmd, arg]]]]],
                                ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                                [ret, rc]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', cmd, 2],
                        [
                            'let',
                            [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 2, ['and', arg, 1]]]]]],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, 0]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['==', cmd, 3], ['==', cmd, 4]],
                        [
                            'let',
                            [[fl, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 3]]]]],
                            ['if', ['<', fl, 0], [tailcall, "rt_pal_neg_errno"]],
                            [
                                'if',
                                ['==', cmd, 3],
                                [
                                    ret,
                                    [
                                        'or',
                                        ['and', fl, 3],
                                        ['or', ['if', ['!=', ['and', fl, 4], 0], 2048, 0], ['if', ['!=', ['and', fl, 8], 0], 1024, 0]]
                                    ]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [
                                        nfl,
                                        i64,
                                        [
                                            'or',
                                            ['and', fl, -13],
                                            ['or', ['if', ['!=', ['and', arg, 2048], 0], 4, 0], ['if', ['!=', ['and', arg, 1024], 0], 8, 0]]
                                        ]
                                    ],
                                    [rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 4, nfl]]]]
                                ],
                                ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                                [ret, 0]
                            ]
                        ]
                    ],
                    [ret, -22]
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
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pipe", 0, fds]]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let',
                            [
                                [rfd, i64, [sext, i64, [load, i32, ['i64->ptr', fds], 0]]],
                                [wfd, i64, [sext, i64, [load, i32, ['i64->ptr', fds], 4]]],
                                [err, i64, 0]
                            ],
                            [
                                'if',
                                ['!=', ['and', flags, 524288], 0],
                                [
                                    progn,
                                    ['set!', err, [call, "rt_pal_fcntl_cloexec", rfd]],
                                    ['if', ['==', err, 0], ['set!', err, [call, "rt_pal_fcntl_cloexec", wfd]]]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['==', err, 0], ['!=', ['and', flags, 2048], 0]],
                                [
                                    progn,
                                    ['set!', err, [call, "rt_pal_fcntl_nonblock", rfd, 1]],
                                    ['if', ['==', err, 0], ['set!', err, [call, "rt_pal_fcntl_nonblock", wfd, 1]]]
                                ]
                            ],
                            [
                                'if',
                                ['!=', err, 0],
                                [progn, ['call-void', "rt_pal_close", rfd], ['call-void', "rt_pal_close", wfd], [ret, err]]
                            ],
                            [ret, 0]
                        ]
                    ]
                ],
                [portable, [ret, [sys, pipe2, fds, flags]]]
            ]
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
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [dfd, i64, ['if', ['==', dirfd, -100], -2, dirfd]],
                            [dfl, i64, ['if', ['!=', ['and', flags, 512], 0], 128, 0]],
                            [rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "unlinkat", 0, dfd, path, dfl]]]]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, unlinkat, dirfd, path, flags]]]
            ]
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "fchmod", 0, fd, mode]]]]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "waitpid", 0, pid, st_ptr, opts]]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'if',
                            ['and', ['>', rc, 0], ['!=', st_ptr, 0]],
                            [
                                'let*',
                                [[ws, i64, [zext, i64, [load, i32, ['i64->ptr', st_ptr], 0]]], [lo, i64, ['and', ws, 127]]],
                                [
                                    'if',
                                    ['==', lo, 127],
                                    [
                                        'let',
                                        [[ls, i64, [call, "rt_pal_unmap_sig", ['and', [shr, ws, 8], 255]]]],
                                        [
                                            'if',
                                            ['>', ls, 0],
                                            [store, i32, ['i64->ptr', st_ptr], 0, [trunc, i32, ['or', ['and', ws, -65281], [shl, ls, 8]]]]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['!=', lo, 0],
                                        [
                                            'let',
                                            [[ls, i64, [call, "rt_pal_unmap_sig", lo]]],
                                            [
                                                'if',
                                                ['>', ls, 0],
                                                [store, i32, ['i64->ptr', st_ptr], 0, [trunc, i32, ['or', ['and', ws, -128], ls]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, wait4, pid, st_ptr, opts, ru]]]
            ]
        ],
        [
            routine,
            "rt_pal_waitid_exited_nowait",
            [[pid, i64], [si, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "waitid", 0, 1, pid, si, 36]]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, -38]]
            ]
        ],
        [
            routine,
            "rt_pal_waitid_exited_nowait_nohang",
            [[pid, i64], [si, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "waitid", 0, 1, pid, si, 37]]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, -38]]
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
                        [[dsig, i64, ['if', ['==', sig, 0], 0, [call, "rt_pal_map_sig", sig]]]],
                        ['if', ['<', dsig, 0], [ret, -22]],
                        [
                            'let',
                            [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "kill", 0, pid, dsig]]]]],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, 0]
                        ]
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "dup2", 0, oldfd, newfd]]]]],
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
                        [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "ioctl", 2, fd, req, arg]]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, ioctl, fd, req, arg]]]
            ]
        ],
        [routine, "rt_pal_sys_enosys0", nil, '->', [i64], [attrs, noguard], [ret, -38]],
        [routine, "rt_pal_sys_enosys1", [[a0, i64]], '->', [i64], [attrs, noguard], [ret, -38]],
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
            "rt_pal_map_rlimit_res",
            [[res, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', res, 0], [ret, 0]],
            ['if', ['==', res, 1], [ret, 1]],
            ['if', ['==', res, 2], [ret, 2]],
            ['if', ['==', res, 3], [ret, 3]],
            ['if', ['==', res, 4], [ret, 4]],
            ['if', ['==', res, 5], [ret, 5]],
            ['if', ['==', res, 6], [ret, 7]],
            ['if', ['==', res, 7], [ret, 8]],
            ['if', ['==', res, 8], [ret, 6]],
            ['if', ['==', res, 9], [ret, 5]],
            [ret, -1]
        ],
        [
            routine,
            "rt_pal_map_sig",
            [[sig, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', sig, 1], ['>', sig, 31]], [ret, -1]],
            ['if', ['==', sig, 7], [ret, 10]],
            ['if', ['==', sig, 10], [ret, 30]],
            ['if', ['==', sig, 12], [ret, 31]],
            ['if', ['==', sig, 16], [ret, -1]],
            ['if', ['==', sig, 17], [ret, 20]],
            ['if', ['==', sig, 18], [ret, 19]],
            ['if', ['==', sig, 19], [ret, 17]],
            ['if', ['==', sig, 20], [ret, 18]],
            ['if', ['==', sig, 23], [ret, 16]],
            ['if', ['==', sig, 29], [ret, 23]],
            ['if', ['==', sig, 30], [ret, -1]],
            ['if', ['==', sig, 31], [ret, 12]],
            [ret, sig]
        ],
        [
            routine,
            "rt_pal_unmap_sig",
            [[dsig, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<', dsig, 1], ['>', dsig, 31]], [ret, -1]],
            ['if', ['==', dsig, 7], [ret, -1]],
            ['if', ['==', dsig, 10], [ret, 7]],
            ['if', ['==', dsig, 12], [ret, 31]],
            ['if', ['==', dsig, 16], [ret, 23]],
            ['if', ['==', dsig, 17], [ret, 19]],
            ['if', ['==', dsig, 18], [ret, 20]],
            ['if', ['==', dsig, 19], [ret, 18]],
            ['if', ['==', dsig, 20], [ret, 17]],
            ['if', ['==', dsig, 23], [ret, 29]],
            ['if', ['==', dsig, 29], [ret, -1]],
            ['if', ['==', dsig, 30], [ret, 10]],
            ['if', ['==', dsig, 31], [ret, 12]],
            [ret, dsig]
        ],
        [
            routine,
            "rt_pal_xlate_sigmask",
            [[m, i64], [dir, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[out, i64, 0], [n, i64, 1]],
                [
                    while,
                    ['<=', n, 31],
                    [
                        'if',
                        ['!=', ['and', m, [shl, 1, ['-', n, 1]]], 0],
                        [
                            'let',
                            [[t2, i64, ['if', ['==', dir, 0], [call, "rt_pal_map_sig", n], [call, "rt_pal_unmap_sig", n]]]],
                            ['if', ['>', t2, 0], ['set!', out, ['or', out, [shl, 1, ['-', t2, 1]]]]]
                        ]
                    ],
                    ['set!', n, ['+', n, 1]]
                ],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_pal_sys_sigaction",
            [[sig, i64], [act, i64], [oldact, i64], [sigsetsize, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[dsig, i64, [call, "rt_pal_map_sig", sig]]],
                        ['if', ['<', dsig, 0], [ret, -22]],
                        [
                            'let',
                            [[dact_i, i64, 0], [dold_i, i64, 0], [dact_buf, ptr, [alloca, 16]], [dold_buf, ptr, [alloca, 16]]],
                            [
                                'if',
                                ['!=', act, 0],
                                [
                                    'let*',
                                    [
                                        [ap, ptr, ['i64->ptr', act]],
                                        [h, i64, [load, i64, ap, 0]],
                                        [lf, i64, [load, i64, ap, 8]],
                                        [lm, i64, [load, i64, ap, 24]],
                                        [df, i64, 0]
                                    ],
                                    ['if', ['!=', ['and', lf, 1], 0], ['set!', df, ['or', df, 8]]],
                                    ['if', ['!=', ['and', lf, 2], 0], ['set!', df, ['or', df, 32]]],
                                    ['if', ['!=', ['and', lf, 4], 0], ['set!', df, ['or', df, 64]]],
                                    ['if', ['!=', ['and', lf, 134217728], 0], ['set!', df, ['or', df, 1]]],
                                    ['if', ['!=', ['and', lf, 268435456], 0], ['set!', df, ['or', df, 2]]],
                                    ['if', ['!=', ['and', lf, 2147483648], 0], ['set!', df, ['or', df, 4]]],
                                    ['if', ['!=', ['and', lf, 1073741824], 0], ['set!', df, ['or', df, 16]]],
                                    [store, i64, dact_buf, 0, h],
                                    [store, i32, dact_buf, 8, [trunc, i32, [call, "rt_pal_xlate_sigmask", lm, 0]]],
                                    [store, i32, dact_buf, 12, [trunc, i32, df]],
                                    ['set!', dact_i, ['ptr->i64', dact_buf]]
                                ]
                            ],
                            [
                                'if',
                                ['!=', oldact, 0],
                                [progn, [memset, dold_buf, [trunc, i8, 0], 16], ['set!', dold_i, ['ptr->i64', dold_buf]]]
                            ],
                            [
                                'let',
                                [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "sigaction", 0, dsig, dact_i, dold_i]]]]],
                                ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                                [
                                    'if',
                                    ['!=', oldact, 0],
                                    [
                                        'let*',
                                        [[op, ptr, ['i64->ptr', oldact]], [df, i64, [zext, i64, [load, i32, dold_buf, 12]]], [lf, i64, 0]],
                                        [memset, op, [trunc, i8, 0], 32],
                                        [store, i64, op, 0, [load, i64, dold_buf, 0]],
                                        ['if', ['!=', ['and', df, 8], 0], ['set!', lf, ['or', lf, 1]]],
                                        ['if', ['!=', ['and', df, 32], 0], ['set!', lf, ['or', lf, 2]]],
                                        ['if', ['!=', ['and', df, 64], 0], ['set!', lf, ['or', lf, 4]]],
                                        ['if', ['!=', ['and', df, 1], 0], ['set!', lf, ['or', lf, 134217728]]],
                                        ['if', ['!=', ['and', df, 2], 0], ['set!', lf, ['or', lf, 268435456]]],
                                        ['if', ['!=', ['and', df, 4], 0], ['set!', lf, ['or', lf, 2147483648]]],
                                        ['if', ['!=', ['and', df, 16], 0], ['set!', lf, ['or', lf, 1073741824]]],
                                        [store, i64, op, 8, lf],
                                        [store, i64, op, 24, [call, "rt_pal_xlate_sigmask", [zext, i64, [load, i32, dold_buf, 8]], 1]]
                                    ]
                                ],
                                [ret, 0]
                            ]
                        ]
                    ]
                ],
                [portable, [ret, [sys, rt_sigaction, sig, act, oldact, sigsetsize]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_getrlimit",
            [[res, i64], [rlim, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[dres, i64, [call, "rt_pal_map_rlimit_res", res]]],
                        ['if', ['<', dres, 0], [ret, -22]],
                        [
                            'let',
                            [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "getrlimit", 0, dres, rlim]]]]],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [
                                'let*',
                                [[rp, ptr, ['i64->ptr', rlim]], [cur, i64, [load, i64, rp, 0]], [mx, i64, [load, i64, rp, 8]]],
                                ['if', ['==', cur, 9223372036854775807], [store, i64, rp, 0, -1]],
                                ['if', ['==', mx, 9223372036854775807], [store, i64, rp, 8, -1]]
                            ],
                            [ret, 0]
                        ]
                    ]
                ],
                [portable, [ret, [sys, getrlimit, res, rlim]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_prlimit64",
            [[pid, i64], [res, i64], [newlim, i64], [oldlim, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    ['if', ['!=', pid, 0], [ret, -38]],
                    [
                        'let',
                        [[dres, i64, [call, "rt_pal_map_rlimit_res", res]]],
                        ['if', ['<', dres, 0], [ret, -22]],
                        [
                            'if',
                            ['!=', oldlim, 0],
                            [
                                'let',
                                [[rc1, i64, [call, "rt_pal_sys_getrlimit", res, oldlim]]],
                                ['if', ['<', rc1, 0], [ret, rc1]]
                            ]
                        ],
                        [
                            'if',
                            ['!=', newlim, 0],
                            [
                                'let*',
                                [
                                    [np, ptr, ['i64->ptr', newlim]],
                                    [dnew, ptr, [alloca, 16]],
                                    [cur, i64, [load, i64, np, 0]],
                                    [mx, i64, [load, i64, np, 8]]
                                ],
                                [store, i64, dnew, 0, ['if', ['==', cur, -1], 9223372036854775807, cur]],
                                [store, i64, dnew, 8, ['if', ['==', mx, -1], 9223372036854775807, mx]],
                                [
                                    'let',
                                    [[rc2, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "setrlimit", 0, dres, ['ptr->i64', dnew]]]]]],
                                    ['if', ['<', rc2, 0], [tailcall, "rt_pal_neg_errno"]]
                                ]
                            ]
                        ],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, prlimit64, pid, res, newlim, oldlim]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_fstatat",
            [[dirfd, i64], [path, i64], [out_buf, i64], [flags, i64]],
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
                            [ddirfd, i64, ['if', ['==', dirfd, -100], -2, dirfd]],
                            [dflags, i64, ['if', ['!=', ['and', flags, 256], 0], 32, 0]],
                            [sb, ptr, [alloca, 160]],
                            [sb_i, i64, ['ptr->i64', sb]],
                            [
                                use_fstat,
                                b1,
                                [
                                    'and',
                                    ['!=', ['and', flags, 4096], 0],
                                    ['or', ['==', path, 0], ['==', [zext, i64, [load, i8, ['i64->ptr', path], 0]], 0]]
                                ]
                            ],
                            [
                                rc,
                                i64,
                                [
                                    'if',
                                    use_fstat,
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "fstat", 0, ddirfd, sb_i]]],
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "fstatat", 0, ddirfd, path, sb_i, dflags]]]
                                ]
                            ]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let',
                            [[out, ptr, ['i64->ptr', out_buf]]],
                            [memset, out, [trunc, i8, 0], 128],
                            [store, i64, out, 0, [zext, i64, [load, i32, sb, 0]]],
                            [store, i64, out, 8, [load, i64, sb, 8]],
                            [store, i32, out, 16, [zext, i32, [load, i16, sb, 4]]],
                            [store, i32, out, 20, [zext, i32, [load, i16, sb, 6]]],
                            [store, i32, out, 24, [load, i32, sb, 16]],
                            [store, i32, out, 28, [load, i32, sb, 20]],
                            [store, i64, out, 48, [load, i64, sb, 96]],
                            [store, i64, out, 72, [load, i64, sb, 32]],
                            [store, i64, out, 80, [load, i64, sb, 40]],
                            [store, i64, out, 88, [load, i64, sb, 48]],
                            [store, i64, out, 96, [load, i64, sb, 56]],
                            [store, i64, out, 104, [load, i64, sb, 64]],
                            [store, i64, out, 112, [load, i64, sb, 72]],
                            [ret, 0]
                        ]
                    ]
                ],
                [portable, [ret, [sys, newfstatat, dirfd, path, out_buf, flags]]]
            ]
        ],
        [
            routine,
            "rt_pal_sys_statx",
            [[dirfd, i64], [path, i64], [flags, i64], [mask, i64], [out_buf, i64]],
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
                            [ddirfd, i64, ['if', ['==', dirfd, -100], -2, dirfd]],
                            [dflags, i64, ['if', ['!=', ['and', flags, 256], 0], 32, 0]],
                            [sb, ptr, [alloca, 160]],
                            [sb_i, i64, ['ptr->i64', sb]],
                            [
                                use_fstat,
                                b1,
                                [
                                    'and',
                                    ['!=', ['and', flags, 4096], 0],
                                    ['or', ['==', path, 0], ['==', [zext, i64, [load, i8, ['i64->ptr', path], 0]], 0]]
                                ]
                            ],
                            [
                                rc,
                                i64,
                                [
                                    'if',
                                    use_fstat,
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "fstat", 0, ddirfd, sb_i]]],
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "fstatat", 0, ddirfd, path, sb_i, dflags]]]
                                ]
                            ]
                        ],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'let*',
                            [[out, ptr, ['i64->ptr', out_buf]], [sdev, i64, [zext, i64, [load, i32, sb, 0]]]],
                            [memset, out, [trunc, i8, 0], 256],
                            [store, i32, out, 0, [trunc, i32, 2047]],
                            [store, i32, out, 16, [zext, i32, [load, i16, sb, 6]]],
                            [store, i32, out, 20, [load, i32, sb, 16]],
                            [store, i32, out, 24, [load, i32, sb, 20]],
                            [store, i16, out, 28, [load, i16, sb, 4]],
                            [store, i64, out, 32, [load, i64, sb, 8]],
                            [store, i64, out, 40, [load, i64, sb, 96]],
                            [store, i64, out, 64, [load, i64, sb, 32]],
                            [store, i32, out, 72, [trunc, i32, [load, i64, sb, 40]]],
                            [store, i64, out, 80, [load, i64, sb, 80]],
                            [store, i32, out, 88, [trunc, i32, [load, i64, sb, 88]]],
                            [store, i64, out, 96, [load, i64, sb, 64]],
                            [store, i32, out, 104, [trunc, i32, [load, i64, sb, 72]]],
                            [store, i64, out, 112, [load, i64, sb, 48]],
                            [store, i32, out, 120, [trunc, i32, [load, i64, sb, 56]]],
                            [store, i32, out, 136, [trunc, i32, ['and', [shr, sdev, 24], 255]]],
                            [store, i32, out, 140, [trunc, i32, ['and', sdev, 16777215]]],
                            [ret, 0]
                        ]
                    ]
                ],
                [portable, [ret, [sys, statx, dirfd, path, flags, mask, out_buf]]]
            ]
        ]
    ].

%% Return FFI value marshaling, cleanup unwind, error buffer, and foreign-memory builtins (§3.2). Every builtin that
%% reads, writes, copies, allocates or frees foreign memory (and the raw-pointer sys-fd-*-ptr ones) starts with the
%% Tier-1 gate (sandbox == 2 tail-calls rt_ffi_sb_cap_val): a host closure handed to a sandbox reaches these entries
%% past every static check. So do the c-str marshalers (rt_ffi_val_to_cstr_buf, rt_ffi_cstr_to_val), behind the gate
%% air-lower emits ahead of every extern-c call and ffi-callback address. ffi-ptr-add, ffi-null-ptr, ffi-ptr-null?
%% and the scalar marshalers only compute, compare or convert integers and floats.
xa_air_rt_pal_ffi_routines() ->
    [
        [
            routine,
            "rt_ffi_sb_cap_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_sb_cap_err"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_ffi_sb_cap_i64",
            nil,
            '->',
            [i64],
            [attrs, noguard, noreturn],
            ['call-void', "rt_sb_cap_err"],
            [ret, 0]
        ],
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
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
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
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_i64"]],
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
                        ['u<=', ['+', i, 8], slen],
                        [
                            'let',
                            [[x, i64, [load, i64, ['i64->ptr', ['+', src, i]], 0]]],
                            [
                                'if',
                                ['!=', ['and', ['and', ['-', x, 72340172838076673], ['xor', x, -1]], -9187201950435737472], 0],
                                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_cstr_nul"]], [ret, 0]]
                            ],
                            ['set!', i, ['+', i, 8]]
                        ]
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
                        'if',
                        ['u<', slen, 1024],
                        [
                            'let*',
                            [
                                [tc, i64, ['tc-load', base]],
                                [top, i64, [load, i64, ['i64->ptr', ['+', tc, 70080]], 0]],
                                [need, i64, ['and', ['+', slen, 32], -16]]
                            ],
                            [
                                'if',
                                ['and', ['>=', top, 0], ['u<=', ['+', top, need], 2048]],
                                [
                                    'let',
                                    [[node, i64, ['+', ['+', tc, 70144], top]]],
                                    [store, i64, ['i64->ptr', node], 0, ['tc-load', 'ffi-cleanup-top']],
                                    [store, i64, ['i64->ptr', node], 8, 0],
                                    ['tc-store', 'ffi-cleanup-top', node],
                                    [store, i64, ['i64->ptr', ['+', tc, 70080]], 0, ['+', top, need]],
                                    ['if', ['>', slen, 0], [memcpy, ['i64->ptr', ['+', node, 16]], ['i64->ptr', src], slen]],
                                    [store, i8, ['i64->ptr', ['+', ['+', node, 16], slen]], 0, [trunc, i8, 0]],
                                    [ret, ['+', node, 16]]
                                ]
                            ]
                        ]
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
            "rt_ffi_cleanup_free_node",
            [[node, i64], [sz, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['==', sz, 0],
                [
                    'let',
                    [[tc, i64, ['tc-load', base]]],
                    [store, i64, ['i64->ptr', ['+', tc, 70080]], 0, ['-', node, ['+', tc, 70144]]],
                    [ret]
                ]
            ],
            ['call-void', "rt_pal_munmap_raw", node, sz]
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
                        ['call-void', "rt_ffi_cleanup_free_node", cur, sz]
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
                        ['call-void', "rt_ffi_cleanup_free_node", cur, sz],
                        ['set!', cur, prev]
                    ]
                ],
                ['tc-store', 'ffi-cleanup-top', target_top]
            ]
        ],
        [
            routine,
            "rt_lib_err_active_add",
            [[delta, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [portable, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_err_active"]], 0, delta], [ret]]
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
                    [n, i64, ['if', ['<', msg_len, 0], 0, ['if', ['>', msg_len, 1023], 1023, msg_len]]]
                ],
                [
                    'if',
                    ['and', ['!=', msg_ptr, 0], ['>', n, 0]],
                    [memcpy, ['i64->ptr', dst], ['i64->ptr', msg_ptr], n]
                ],
                [store, i8, ['i64->ptr', ['+', dst, n]], 0, [trunc, i8, 0]],
                [
                    'if',
                    ['==', ['tc-load', 'ffi-last-err'], 0],
                    [progn, ['tc-store', 'ffi-last-err', 1], ['call-void', "rt_lib_err_active_add", 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_clear_last_err",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['!=', ['tc-load', 'ffi-last-err'], 0],
                [progn, ['tc-store', 'ffi-last-err', 0], ['call-void', "rt_lib_err_active_add", -1]]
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
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]]],
                        [
                            'if',
                            ['and', ['>=', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                            [ret, ['i64->val', sum]]
                        ]
                    ]
                ]
            ],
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
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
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
                ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", p, n]],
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
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let*',
                [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [cap, i64, [call, "rt_ffi_val_to_i64", capv]]],
                [
                    'if',
                    ['==', p, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [[w, i64, ['val->i64', b]], [tg, i64, ['and', w, 7]]],
                    [
                        'if',
                        ['==', tg, 5],
                        [
                            'let*',
                            [[obj, i64, ['-', w, 5]], [hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                            [
                                'if',
                                ['!=', ['and', hdr, 248], 248],
                                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_not_u8v_or_str"]], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[n, i64, [load, i64, ['i64->ptr', obj], 8]]],
                                [
                                    'if',
                                    ['or', ['<', cap, 0], ['u>', n, cap]],
                                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                                ],
                                [
                                    'if',
                                    ['>', n, 0],
                                    [
                                        progn,
                                        [call, "rt_ffi_ptr_add_raw", p, n],
                                        [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', obj, 16]], n]
                                    ]
                                ],
                                [tailcall, "rt_ffi_i64_to_val", n]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['!=', tg, 2],
                        [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_not_u8v_or_str"]], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [[obj, i64, ['-', w, 2]], [n, i64, [load, i64, ['i64->ptr', obj], 8]]],
                        [
                            'if',
                            ['or', ['<', cap, 0], ['u>', n, cap]],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                        ],
                        [
                            'if',
                            ['>', n, 0],
                            [
                                progn,
                                [call, "rt_ffi_ptr_add_raw", p, n],
                                [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', obj, 16]], n]
                            ]
                        ],
                        [tailcall, "rt_ffi_i64_to_val", n]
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
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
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
                ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", p, n]],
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
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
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
                            'let',
                            [[addr, i64, ['+', p, n]]],
                            [
                                'if',
                                ['and', ['>', n, 0], ['u<', addr, p]],
                                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_ptr_ovf"]], [ret, [nil]]]
                            ],
                            [
                                'if',
                                ['==', [zext, i64, [load, i8, ['i64->ptr', addr], 0]], 0],
                                [progn, ['set!', found, 1], [break]]
                            ]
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
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]]],
                        [
                            'if',
                            ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                            [
                                'let*',
                                [[x, i64, [load, i64, ['i64->ptr', [sar, sum, 3]], 0]], [s, i64, [shl, x, 3]]],
                                ['if', ['==', [sar, s, 3], x], [ret, ['i64->val', s]]],
                                [tailcall, "rt_i64_to_val", x]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                ],
                [
                    'if',
                    ['==', addr, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                ['let', [[x, i64, [load, i64, ['i64->ptr', addr], 0]]], [tailcall, "rt_ffi_i64_to_val", x]]
            ]
        ],
        [
            routine,
            "rt_ffi_write_i64",
            [[pv, val], [offv, val], [v, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]], [wv, i64, ['val->i64', v]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', ['or', wp, wo], wv], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]]],
                        [
                            'if',
                            ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                            [progn, [store, i64, ['i64->ptr', [sar, sum, 3]], 0, [sar, wv, 3]], [ret, [nil]]]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                ],
                [
                    'if',
                    ['==', addr, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[x, i64, [call, "rt_ffi_val_to_i64", v]]],
                    [store, i64, ['i64->ptr', addr], 0, x],
                    [ret, [nil]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_read_f64",
            [[pv, val], [offv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]]],
                        [
                            'if',
                            ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                            [tailcall, "rt_f64_box", [load, f64, ['i64->ptr', [sar, sum, 3]], 0]]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                ],
                [
                    'if',
                    ['==', addr, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                ['let', [[x, f64, [load, f64, ['i64->ptr', addr], 0]]], [tailcall, "rt_f64_box", x]]
            ]
        ],
        [
            routine,
            "rt_ffi_write_f64",
            [[pv, val], [offv, val], [v, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]]],
                        [
                            'if',
                            ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                            [
                                'let',
                                [[x, f64, [call, "rt_f64_unbox", v]]],
                                [store, f64, ['i64->ptr', [sar, sum, 3]], 0, x],
                                [ret, [nil]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                ],
                [
                    'if',
                    ['==', addr, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                ['let', [[x, f64, [call, "rt_f64_unbox", v]]], [store, f64, ['i64->ptr', addr], 0, x], [ret, [nil]]]
            ]
        ],
        [
            routine,
            "rt_ffi_read_u8",
            [[pv, val], [offv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]]],
                        [
                            'if',
                            ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                            [
                                'let',
                                [[b, i8, [load, i8, ['i64->ptr', [sar, sum, 3]], 0]]],
                                [ret, ['i64->val', [shl, [zext, i64, b], 3]]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]
                ],
                [
                    'if',
                    ['==', addr, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                ['let', [[b, i8, [load, i8, ['i64->ptr', addr], 0]]], [ret, ['i64->val', [shl, [zext, i64, b], 3]]]]
            ]
        ],
        [
            routine,
            "rt_ffi_write_u8",
            [[pv, val], [offv, val], [bv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [wo, i64, ['val->i64', offv]], [wb, i64, ['val->i64', bv]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', ['or', wp, wo], wb], 7], 0], ['>', wp, 0]],
                    [
                        'let',
                        [[sum, i64, ['+', wp, wo]], [bi, i64, [sar, wb, 3]]],
                        [
                            'if',
                            [
                                'and',
                                ['and', ['>', sum, 0], ['if', ['>=', wo, 0], ['>=', sum, wp], ['<=', sum, wp]]],
                                ['and', ['>=', bi, 0], ['<=', bi, 255]]
                            ],
                            [progn, [store, i8, ['i64->ptr', [sar, sum, 3]], 0, [trunc, i8, bi]], [ret, [nil]]]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [off, i64, [call, "rt_ffi_val_to_i64", offv]],
                    [addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]],
                    [bi, i64, [call, "rt_ffi_val_to_i64", bv]]
                ],
                [
                    'if',
                    ['==', addr, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['<', bi, 0], ['>', bi, 255]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, [nil]]]
                ],
                [store, i8, ['i64->ptr', addr], 0, [trunc, i8, bi]],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_ffi_memcpy",
            [[dstv, val], [srcv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wd, i64, ['val->i64', dstv]], [ws, i64, ['val->i64', srcv]], [wn, i64, ['val->i64', nv]]],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['or', ['or', wd, ws], wn], 7], 0],
                        ['and', ['>', wd, 0], ['and', ['>', ws, 0], ['>=', wn, 0]]]
                    ],
                    [
                        'let',
                        [[d, i64, [sar, wd, 3]], [s, i64, [sar, ws, 3]], [n, i64, [sar, wn, 3]]],
                        [
                            'if',
                            ['and', ['u<=', n, 268435456], ['and', ['u>=', ['+', d, n], d], ['u>=', ['+', s, n], s]]],
                            [tailcall, "rt_ffi_memcpy_raw", d, s, n]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [d, i64, [call, "rt_ffi_val_to_u64", dstv]],
                    [s, i64, [call, "rt_ffi_val_to_u64", srcv]],
                    [n, i64, [call, "rt_ffi_val_to_i64", nv]]
                ],
                [
                    'if',
                    ['or', ['==', d, 0], ['==', s, 0]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['<', n, 0], ['u>', n, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                ['if', ['>', n, 0], [progn, [call, "rt_ffi_ptr_add_raw", d, n], [call, "rt_ffi_ptr_add_raw", s, n]]],
                [tailcall, "rt_ffi_memcpy_raw", d, s, n]
            ]
        ],
        [
            routine,
            "rt_ffi_memset",
            [[dstv, val], [bv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let*',
                [
                    [d, i64, [call, "rt_ffi_val_to_u64", dstv]],
                    [bi, i64, [call, "rt_ffi_val_to_i64", bv]],
                    [n, i64, [call, "rt_ffi_val_to_i64", nv]]
                ],
                [
                    'if',
                    ['==', d, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['<', bi, 0], ['>', bi, 255]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_int_ovf"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['<', n, 0], ['u>', n, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['>', n, 0],
                    [
                        progn,
                        [call, "rt_ffi_ptr_add_raw", d, n],
                        [
                            'let',
                            [[i, i64, 0], [dp, ptr, ['i64->ptr', d]], [bb, i8, [trunc, i8, bi]]],
                            [while, ['<', i, n], [store, i8, dp, i, bb], ['set!', i, ['+', i, 1]]]
                        ]
                    ]
                ],
                [tailcall, "rt_ffi_i64_to_val", n]
            ]
        ],
        [
            routine,
            "rt_ffi_read_f64_vec",
            [[pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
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
                    ['or', ['<', n, 0], ['u>', n, 33554432]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", p, [shl, n, 3]]],
                [
                    'let*',
                    [
                        [totb, i64, ['+', 16, [shl, n, 3]]],
                        [raw, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', raw]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 56]],
                    [store, i64, pp, 8, n],
                    ['if', ['>', n, 0], [memcpy, ['i64->ptr', ['+', raw, 16]], ['i64->ptr', p], [shl, n, 3]]],
                    [ret, ['i64->val', ['or', raw, 5]]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_read_f64_vec_into",
            [[dstv, val], [pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wd, i64, ['val->i64', dstv]]],
                ['if', ['!=', ['and', wd, 7], 5], [tailcall, "rt_w1d_err_not_f64v_val", wd]],
                [
                    'let*',
                    [[ov, i64, ['-', wd, 5]], [hdr, i64, [load, i64, ['i64->ptr', ov], 0]]],
                    ['if', ['!=', ['and', hdr, 248], 56], [tailcall, "rt_w1d_err_not_f64v_val", wd]],
                    [
                        'let*',
                        [[nchk, i64, [call, "rt_ffi_val_to_i64", nv]], [dlen0, i64, [load, i64, ['i64->ptr', ov], 8]]],
                        [
                            'if',
                            ['or', ['<', nchk, 0], ['!=', nchk, dlen0]],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                        ]
                    ],
                    [tailcall, "rt_ffi_read_f64_vec", pv, nv]
                ]
            ]
        ],
        [
            routine,
            "rt_fbip_ffi_read_f64_vec_into",
            [[dstv, val], [pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wd, i64, ['val->i64', dstv]]],
                ['if', ['!=', ['and', wd, 7], 5], [tailcall, "rt_w1d_err_not_f64v_val", wd]],
                [
                    'let*',
                    [[ov, i64, ['-', wd, 5]], [hdr, i64, [load, i64, ['i64->ptr', ov], 0]]],
                    ['if', ['!=', ['and', hdr, 248], 56], [tailcall, "rt_w1d_err_not_f64v_val", wd]],
                    [
                        'let*',
                        [
                            [nchk, i64, [call, "rt_ffi_val_to_i64", nv]],
                            [dlen0, i64, [load, i64, ['i64->ptr', ['-', wd, 5]], 8]]
                        ],
                        [
                            'if',
                            ['or', ['<', nchk, 0], ['!=', nchk, dlen0]],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [ns, i64, ['tc-load', 'nursery-start']],
                            [ab, i64, ['tc-load', 'arena-base']],
                            [ne, i64, ['tc-load', 'nursery-end']],
                            [lo, i64, [select, ['u<', ns, ab], ab, ns]]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['or', ['u<', ov, lo], ['u>=', ov, ne]],
                                [
                                    'or',
                                    ['!=', ab, 0],
                                    ['!=', ['tc-load', 'arena-depth'], 0],
                                    ['and', ['!=', ['tc-load', sandbox], 0], ['!=', ['tc-load', sandbox], 3]],
                                    ['u<', ov, ['tc-load', 'old-start']],
                                    ['u>=', ov, ['tc-load', 'old-bump']]
                                ]
                            ],
                            [tailcall, "rt_ffi_read_f64_vec", pv, nv]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                            [n, i64, [call, "rt_ffi_val_to_i64", nv]],
                            [dlen, i64, [load, i64, ['i64->ptr', ov], 8]]
                        ],
                        [
                            'if',
                            ['==', p, 0],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                        ],
                        [
                            'if',
                            ['or', ['<', n, 0], ['!=', n, dlen]],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                        ],
                        [
                            'if',
                            ['>', n, 0],
                            [
                                progn,
                                [call, "rt_ffi_ptr_add_raw", p, [shl, n, 3]],
                                [memcpy, ['i64->ptr', ['+', ov, 16]], ['i64->ptr', p], [shl, n, 3]]
                            ]
                        ],
                        [ret, dstv]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_f64_vec",
            [[pv, val], [capv, val], [v, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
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
                    [[w, i64, ['val->i64', v]]],
                    ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_f64v_val", w]],
                    [
                        'let*',
                        [[ov, i64, ['-', w, 5]], [hdr, i64, [load, i64, ['i64->ptr', ov], 0]]],
                        ['if', ['!=', ['and', hdr, 248], 56], [tailcall, "rt_w1d_err_not_f64v_val", w]],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', ov], 8]]],
                            [
                                'if',
                                ['or', ['<', cap, 0], ['u>', n, cap]],
                                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                            ],
                            [
                                'if',
                                ['>', n, 0],
                                [
                                    progn,
                                    [call, "rt_ffi_ptr_add_raw", p, [shl, n, 3]],
                                    [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', ov, 16]], [shl, n, 3]]
                                ]
                            ],
                            [tailcall, "rt_ffi_i64_to_val", n]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_read_i64_vec",
            [[pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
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
                    ['or', ['<', n, 0], ['u>', n, 33554432]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", p, [shl, n, 3]]],
                [
                    'let*',
                    [
                        [totb, i64, ['+', 16, [shl, n, 3]]],
                        [raw, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', raw]]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 136]],
                    [store, i64, pp, 8, n],
                    ['if', ['>', n, 0], [memcpy, ['i64->ptr', ['+', raw, 16]], ['i64->ptr', p], [shl, n, 3]]],
                    [ret, ['i64->val', ['or', raw, 5]]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_i64_vec",
            [[pv, val], [capv, val], [v, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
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
                    [[w, i64, ['val->i64', v]]],
                    ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_i64v_val", w]],
                    [
                        'let*',
                        [[ov, i64, ['-', w, 5]], [hdr, i64, [load, i64, ['i64->ptr', ov], 0]]],
                        ['if', ['!=', ['and', hdr, 248], 136], [tailcall, "rt_w1d_err_not_i64v_val", w]],
                        [
                            'let',
                            [[n, i64, [load, i64, ['i64->ptr', ov], 8]]],
                            [
                                'if',
                                ['or', ['<', cap, 0], ['u>', n, cap]],
                                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                            ],
                            [
                                'if',
                                ['>', n, 0],
                                [
                                    progn,
                                    [call, "rt_ffi_ptr_add_raw", p, [shl, n, 3]],
                                    [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', ov, 16]], [shl, n, 3]]
                                ]
                            ],
                            [tailcall, "rt_ffi_i64_to_val", n]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_f64_dot_avx",
            [[pa, ptr], [pb, ptr], [m, i64]],
            '->',
            [f64],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        'let',
                        [
                            [y0, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [y1, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [y2, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [y3, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [ca, ptr, pa],
                            [cb, ptr, pb],
                            [k, i64, 0],
                            [lim16, i64, ['and', m, -16]],
                            [lim32, i64, ['and', m, -32]],
                            [res, f64, [f, 0.0]]
                        ],
                        [
                            while,
                            ['<', k, lim32],
                            ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 0], [vload, [vec, f64, 4], cb, 0], y0]],
                            ['set!', y1, [vfma, [vload, [vec, f64, 4], ca, 32], [vload, [vec, f64, 4], cb, 32], y1]],
                            ['set!', y2, [vfma, [vload, [vec, f64, 4], ca, 64], [vload, [vec, f64, 4], cb, 64], y2]],
                            ['set!', y3, [vfma, [vload, [vec, f64, 4], ca, 96], [vload, [vec, f64, 4], cb, 96], y3]],
                            ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 128], [vload, [vec, f64, 4], cb, 128], y0]],
                            ['set!', y1, [vfma, [vload, [vec, f64, 4], ca, 160], [vload, [vec, f64, 4], cb, 160], y1]],
                            ['set!', y2, [vfma, [vload, [vec, f64, 4], ca, 192], [vload, [vec, f64, 4], cb, 192], y2]],
                            ['set!', y3, [vfma, [vload, [vec, f64, 4], ca, 224], [vload, [vec, f64, 4], cb, 224], y3]],
                            ['set!', ca, ['ptr+', ca, 256]],
                            ['set!', cb, ['ptr+', cb, 256]],
                            ['set!', k, ['+', k, 32]]
                        ],
                        [
                            'if',
                            ['<', k, lim16],
                            [
                                progn,
                                ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 0], [vload, [vec, f64, 4], cb, 0], y0]],
                                ['set!', y1, [vfma, [vload, [vec, f64, 4], ca, 32], [vload, [vec, f64, 4], cb, 32], y1]],
                                ['set!', y2, [vfma, [vload, [vec, f64, 4], ca, 64], [vload, [vec, f64, 4], cb, 64], y2]],
                                ['set!', y3, [vfma, [vload, [vec, f64, 4], ca, 96], [vload, [vec, f64, 4], cb, 96], y3]],
                                ['set!', ca, ['ptr+', ca, 128]],
                                ['set!', cb, ['ptr+', cb, 128]],
                                ['set!', k, ['+', k, 16]]
                            ]
                        ],
                        ['set!', y0, [vadd, y0, y1]],
                        ['set!', y2, [vadd, y2, y3]],
                        ['set!', y0, [vadd, y0, y2]],
                        [
                            while,
                            ['<=', ['+', k, 4], m],
                            ['set!', y0, [vfma, [vload, [vec, f64, 4], ca, 0], [vload, [vec, f64, 4], cb, 0], y0]],
                            ['set!', ca, ['ptr+', ca, 32]],
                            ['set!', cb, ['ptr+', cb, 32]],
                            ['set!', k, ['+', k, 4]]
                        ],
                        [
                            'let*',
                            [
                                [hi, [vec, f64, 2], [vget, [vec, f64, 2], y0, 1]],
                                [lo, [vec, f64, 2], [vget, [vec, f64, 2], y0, 0]]
                            ],
                            [vzeroupper],
                            [
                                'let',
                                [[x, [vec, f64, 2], [vadd, lo, hi]]],
                                [
                                    'if',
                                    ['<=', ['+', k, 2], m],
                                    [
                                        progn,
                                        ['set!', x, [vadd, x, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                                        ['set!', ca, ['ptr+', ca, 16]],
                                        ['set!', cb, ['ptr+', cb, 16]],
                                        ['set!', k, ['+', k, 2]]
                                    ]
                                ],
                                ['set!', res, [fadd, [vget, f64, x, 0], [vget, f64, x, 1]]],
                                ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]]
                            ]
                        ],
                        [ret, res]
                    ]
                ],
                [
                    aarch64,
                    [
                        'let',
                        [
                            [a0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [b0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [a1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [b1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [a2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [b2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [a3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [b3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [ca, ptr, pa],
                            [cb, ptr, pb],
                            [k, i64, 0],
                            [lim16, i64, ['and', m, -16]],
                            [res, f64, [f, 0.0]]
                        ],
                        [
                            while,
                            ['<', k, lim16],
                            ['set!', a0, [vfma, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0], a0]],
                            ['set!', b0, [vfma, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16], b0]],
                            ['set!', a1, [vfma, [vload, [vec, f64, 2], ca, 32], [vload, [vec, f64, 2], cb, 32], a1]],
                            ['set!', b1, [vfma, [vload, [vec, f64, 2], ca, 48], [vload, [vec, f64, 2], cb, 48], b1]],
                            ['set!', a2, [vfma, [vload, [vec, f64, 2], ca, 64], [vload, [vec, f64, 2], cb, 64], a2]],
                            ['set!', b2, [vfma, [vload, [vec, f64, 2], ca, 80], [vload, [vec, f64, 2], cb, 80], b2]],
                            ['set!', a3, [vfma, [vload, [vec, f64, 2], ca, 96], [vload, [vec, f64, 2], cb, 96], a3]],
                            ['set!', b3, [vfma, [vload, [vec, f64, 2], ca, 112], [vload, [vec, f64, 2], cb, 112], b3]],
                            ['set!', ca, ['ptr+', ca, 128]],
                            ['set!', cb, ['ptr+', cb, 128]],
                            ['set!', k, ['+', k, 16]]
                        ],
                        ['set!', a0, [vadd, a0, a1]],
                        ['set!', b0, [vadd, b0, b1]],
                        ['set!', a2, [vadd, a2, a3]],
                        ['set!', b2, [vadd, b2, b3]],
                        ['set!', a0, [vadd, a0, a2]],
                        ['set!', b0, [vadd, b0, b2]],
                        [
                            while,
                            ['<=', ['+', k, 4], m],
                            ['set!', a0, [vfma, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0], a0]],
                            ['set!', b0, [vfma, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16], b0]],
                            ['set!', ca, ['ptr+', ca, 32]],
                            ['set!', cb, ['ptr+', cb, 32]],
                            ['set!', k, ['+', k, 4]]
                        ],
                        [
                            'let',
                            [[x, [vec, f64, 2], [vadd, a0, b0]]],
                            [
                                'if',
                                ['<=', ['+', k, 2], m],
                                [
                                    progn,
                                    ['set!', x, [vadd, x, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                                    ['set!', ca, ['ptr+', ca, 16]],
                                    ['set!', cb, ['ptr+', cb, 16]],
                                    ['set!', k, ['+', k, 2]]
                                ]
                            ],
                            ['set!', res, [fadd, [vget, f64, x, 0], [vget, f64, x, 1]]],
                            ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]]
                        ],
                        [ret, res]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[ca, ptr, pa], [cb, ptr, pb], [k, i64, 0], [res, f64, [f, 0.0]]],
                        [
                            while,
                            ['<', k, m],
                            ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]],
                            ['set!', ca, ['ptr+', ca, 8]],
                            ['set!', cb, ['ptr+', cb, 8]],
                            ['set!', k, ['+', k, 1]]
                        ],
                        [ret, res]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_f64_dot_sse",
            [[pa, ptr], [pb, ptr], [m, i64]],
            '->',
            [f64],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        'let',
                        [
                            [x0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [x1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [x2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [x3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [ca, ptr, pa],
                            [cb, ptr, pb],
                            [k, i64, 0],
                            [lim8, i64, ['and', m, -8]],
                            [res, f64, [f, 0.0]]
                        ],
                        [
                            while,
                            ['<', k, lim8],
                            ['set!', x0, [vadd, x0, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                            ['set!', x1, [vadd, x1, [vmul, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16]]]],
                            ['set!', x2, [vadd, x2, [vmul, [vload, [vec, f64, 2], ca, 32], [vload, [vec, f64, 2], cb, 32]]]],
                            ['set!', x3, [vadd, x3, [vmul, [vload, [vec, f64, 2], ca, 48], [vload, [vec, f64, 2], cb, 48]]]],
                            ['set!', ca, ['ptr+', ca, 64]],
                            ['set!', cb, ['ptr+', cb, 64]],
                            ['set!', k, ['+', k, 8]]
                        ],
                        ['set!', x0, [vadd, x0, x1]],
                        ['set!', x2, [vadd, x2, x3]],
                        ['set!', x0, [vadd, x0, x2]],
                        [
                            while,
                            ['<=', ['+', k, 2], m],
                            ['set!', x0, [vadd, x0, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                            ['set!', ca, ['ptr+', ca, 16]],
                            ['set!', cb, ['ptr+', cb, 16]],
                            ['set!', k, ['+', k, 2]]
                        ],
                        ['set!', res, [fadd, [vget, f64, x0, 0], [vget, f64, x0, 1]]],
                        ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]],
                        [ret, res]
                    ]
                ],
                [
                    aarch64,
                    [
                        'let',
                        [
                            [a0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [b0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [a1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [b1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [a2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [b2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [a3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [b3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [ca, ptr, pa],
                            [cb, ptr, pb],
                            [k, i64, 0],
                            [lim16, i64, ['and', m, -16]],
                            [res, f64, [f, 0.0]]
                        ],
                        [
                            while,
                            ['<', k, lim16],
                            ['set!', a0, [vfma, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0], a0]],
                            ['set!', b0, [vfma, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16], b0]],
                            ['set!', a1, [vfma, [vload, [vec, f64, 2], ca, 32], [vload, [vec, f64, 2], cb, 32], a1]],
                            ['set!', b1, [vfma, [vload, [vec, f64, 2], ca, 48], [vload, [vec, f64, 2], cb, 48], b1]],
                            ['set!', a2, [vfma, [vload, [vec, f64, 2], ca, 64], [vload, [vec, f64, 2], cb, 64], a2]],
                            ['set!', b2, [vfma, [vload, [vec, f64, 2], ca, 80], [vload, [vec, f64, 2], cb, 80], b2]],
                            ['set!', a3, [vfma, [vload, [vec, f64, 2], ca, 96], [vload, [vec, f64, 2], cb, 96], a3]],
                            ['set!', b3, [vfma, [vload, [vec, f64, 2], ca, 112], [vload, [vec, f64, 2], cb, 112], b3]],
                            ['set!', ca, ['ptr+', ca, 128]],
                            ['set!', cb, ['ptr+', cb, 128]],
                            ['set!', k, ['+', k, 16]]
                        ],
                        ['set!', a0, [vadd, a0, a1]],
                        ['set!', b0, [vadd, b0, b1]],
                        ['set!', a2, [vadd, a2, a3]],
                        ['set!', b2, [vadd, b2, b3]],
                        ['set!', a0, [vadd, a0, a2]],
                        ['set!', b0, [vadd, b0, b2]],
                        [
                            while,
                            ['<=', ['+', k, 4], m],
                            ['set!', a0, [vfma, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0], a0]],
                            ['set!', b0, [vfma, [vload, [vec, f64, 2], ca, 16], [vload, [vec, f64, 2], cb, 16], b0]],
                            ['set!', ca, ['ptr+', ca, 32]],
                            ['set!', cb, ['ptr+', cb, 32]],
                            ['set!', k, ['+', k, 4]]
                        ],
                        [
                            'let',
                            [[x, [vec, f64, 2], [vadd, a0, b0]]],
                            [
                                'if',
                                ['<=', ['+', k, 2], m],
                                [
                                    progn,
                                    ['set!', x, [vadd, x, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]],
                                    ['set!', ca, ['ptr+', ca, 16]],
                                    ['set!', cb, ['ptr+', cb, 16]],
                                    ['set!', k, ['+', k, 2]]
                                ]
                            ],
                            ['set!', res, [fadd, [vget, f64, x, 0], [vget, f64, x, 1]]],
                            ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]]
                        ],
                        [ret, res]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[ca, ptr, pa], [cb, ptr, pb], [k, i64, 0], [res, f64, [f, 0.0]]],
                        [
                            while,
                            ['<', k, m],
                            ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]],
                            ['set!', ca, ['ptr+', ca, 8]],
                            ['set!', cb, ['ptr+', cb, 8]],
                            ['set!', k, ['+', k, 1]]
                        ],
                        [ret, res]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_f64_dot_norm_avx",
            [[pa, ptr], [pb, ptr], [m, i64]],
            '->',
            [f64, f64],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64-pc-windows-msvc',
                    [
                        'let',
                        [
                            [dres, f64, [call, "rt_pal_f64_dot_avx", pa, pb, m]],
                            [nres, f64, [call, "rt_pal_f64_dot_avx", pb, pb, m]]
                        ],
                        [ret, dres, nres]
                    ]
                ],
                [
                    'x86-64',
                    [
                        'let',
                        [
                            [d0, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [d1, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [d2, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [d3, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [n0, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [n1, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [n2, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [n3, [vec, f64, 4], [vzero, [vec, f64, 4]]],
                            [ca, ptr, pa],
                            [cb, ptr, pb],
                            [k, i64, 0],
                            [lim16, i64, ['and', m, -16]],
                            [dres, f64, [f, 0.0]],
                            [nres, f64, [f, 0.0]]
                        ],
                        [
                            while,
                            ['<', k, lim16],
                            [
                                'let',
                                [[vb0, [vec, f64, 4], [vload, [vec, f64, 4], cb, 0]]],
                                ['set!', d0, [vfma, [vload, [vec, f64, 4], ca, 0], vb0, d0]],
                                ['set!', n0, [vfma, vb0, vb0, n0]]
                            ],
                            [
                                'let',
                                [[vb1, [vec, f64, 4], [vload, [vec, f64, 4], cb, 32]]],
                                ['set!', d1, [vfma, [vload, [vec, f64, 4], ca, 32], vb1, d1]],
                                ['set!', n1, [vfma, vb1, vb1, n1]]
                            ],
                            [
                                'let',
                                [[vb2, [vec, f64, 4], [vload, [vec, f64, 4], cb, 64]]],
                                ['set!', d2, [vfma, [vload, [vec, f64, 4], ca, 64], vb2, d2]],
                                ['set!', n2, [vfma, vb2, vb2, n2]]
                            ],
                            [
                                'let',
                                [[vb3, [vec, f64, 4], [vload, [vec, f64, 4], cb, 96]]],
                                ['set!', d3, [vfma, [vload, [vec, f64, 4], ca, 96], vb3, d3]],
                                ['set!', n3, [vfma, vb3, vb3, n3]]
                            ],
                            ['set!', ca, ['ptr+', ca, 128]],
                            ['set!', cb, ['ptr+', cb, 128]],
                            ['set!', k, ['+', k, 16]]
                        ],
                        ['set!', d0, [vadd, d0, d1]],
                        ['set!', d2, [vadd, d2, d3]],
                        ['set!', d0, [vadd, d0, d2]],
                        ['set!', n0, [vadd, n0, n1]],
                        ['set!', n2, [vadd, n2, n3]],
                        ['set!', n0, [vadd, n0, n2]],
                        [
                            while,
                            ['<=', ['+', k, 4], m],
                            [
                                'let',
                                [[vb, [vec, f64, 4], [vload, [vec, f64, 4], cb, 0]]],
                                ['set!', d0, [vfma, [vload, [vec, f64, 4], ca, 0], vb, d0]],
                                ['set!', n0, [vfma, vb, vb, n0]]
                            ],
                            ['set!', ca, ['ptr+', ca, 32]],
                            ['set!', cb, ['ptr+', cb, 32]],
                            ['set!', k, ['+', k, 4]]
                        ],
                        [
                            'let*',
                            [
                                [dhi, [vec, f64, 2], [vget, [vec, f64, 2], d0, 1]],
                                [dlo, [vec, f64, 2], [vget, [vec, f64, 2], d0, 0]],
                                [nhi, [vec, f64, 2], [vget, [vec, f64, 2], n0, 1]],
                                [nlo, [vec, f64, 2], [vget, [vec, f64, 2], n0, 0]]
                            ],
                            [vzeroupper],
                            [
                                'let',
                                [[dx, [vec, f64, 2], [vadd, dlo, dhi]], [nx, [vec, f64, 2], [vadd, nlo, nhi]]],
                                [
                                    'if',
                                    ['<=', ['+', k, 2], m],
                                    [
                                        'let',
                                        [[vb, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                                        ['set!', dx, [vadd, dx, [vmul, [vload, [vec, f64, 2], ca, 0], vb]]],
                                        ['set!', nx, [vadd, nx, [vmul, vb, vb]]],
                                        ['set!', ca, ['ptr+', ca, 16]],
                                        ['set!', cb, ['ptr+', cb, 16]],
                                        ['set!', k, ['+', k, 2]]
                                    ]
                                ],
                                ['set!', dres, [fadd, [vget, f64, dx, 0], [vget, f64, dx, 1]]],
                                ['set!', nres, [fadd, [vget, f64, nx, 0], [vget, f64, nx, 1]]],
                                [
                                    'if',
                                    ['<', k, m],
                                    [
                                        'let',
                                        [[sb, f64, [load, f64, cb, 0]]],
                                        ['set!', dres, [fadd, dres, [fmul, [load, f64, ca, 0], sb]]],
                                        ['set!', nres, [fadd, nres, [fmul, sb, sb]]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, dres, nres]
                    ]
                ],
                [
                    aarch64,
                    [
                        'let',
                        [
                            [d0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [d1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [d2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [d3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [n0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [n1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [n2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [n3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [ca, ptr, pa],
                            [cb, ptr, pb],
                            [k, i64, 0],
                            [lim8, i64, ['and', m, -8]],
                            [dres, f64, [f, 0.0]],
                            [nres, f64, [f, 0.0]]
                        ],
                        [
                            while,
                            ['<', k, lim8],
                            [
                                'let',
                                [[vb0, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                                ['set!', d0, [vfma, [vload, [vec, f64, 2], ca, 0], vb0, d0]],
                                ['set!', n0, [vfma, vb0, vb0, n0]]
                            ],
                            [
                                'let',
                                [[vb1, [vec, f64, 2], [vload, [vec, f64, 2], cb, 16]]],
                                ['set!', d1, [vfma, [vload, [vec, f64, 2], ca, 16], vb1, d1]],
                                ['set!', n1, [vfma, vb1, vb1, n1]]
                            ],
                            [
                                'let',
                                [[vb2, [vec, f64, 2], [vload, [vec, f64, 2], cb, 32]]],
                                ['set!', d2, [vfma, [vload, [vec, f64, 2], ca, 32], vb2, d2]],
                                ['set!', n2, [vfma, vb2, vb2, n2]]
                            ],
                            [
                                'let',
                                [[vb3, [vec, f64, 2], [vload, [vec, f64, 2], cb, 48]]],
                                ['set!', d3, [vfma, [vload, [vec, f64, 2], ca, 48], vb3, d3]],
                                ['set!', n3, [vfma, vb3, vb3, n3]]
                            ],
                            ['set!', ca, ['ptr+', ca, 64]],
                            ['set!', cb, ['ptr+', cb, 64]],
                            ['set!', k, ['+', k, 8]]
                        ],
                        ['set!', d0, [vadd, d0, d1]],
                        ['set!', d2, [vadd, d2, d3]],
                        ['set!', d0, [vadd, d0, d2]],
                        ['set!', n0, [vadd, n0, n1]],
                        ['set!', n2, [vadd, n2, n3]],
                        ['set!', n0, [vadd, n0, n2]],
                        [
                            while,
                            ['<=', ['+', k, 2], m],
                            [
                                'let',
                                [[vb, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                                ['set!', d0, [vfma, [vload, [vec, f64, 2], ca, 0], vb, d0]],
                                ['set!', n0, [vfma, vb, vb, n0]]
                            ],
                            ['set!', ca, ['ptr+', ca, 16]],
                            ['set!', cb, ['ptr+', cb, 16]],
                            ['set!', k, ['+', k, 2]]
                        ],
                        ['set!', dres, [fadd, [vget, f64, d0, 0], [vget, f64, d0, 1]]],
                        ['set!', nres, [fadd, [vget, f64, n0, 0], [vget, f64, n0, 1]]],
                        [
                            'if',
                            ['<', k, m],
                            [
                                'let',
                                [[sb, f64, [load, f64, cb, 0]]],
                                ['set!', dres, [fadd, dres, [fmul, [load, f64, ca, 0], sb]]],
                                ['set!', nres, [fadd, nres, [fmul, sb, sb]]]
                            ]
                        ],
                        [ret, dres, nres]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[ca, ptr, pa], [cb, ptr, pb], [k, i64, 0], [dres, f64, [f, 0.0]], [nres, f64, [f, 0.0]]],
                        [
                            while,
                            ['<', k, m],
                            [
                                'let',
                                [[sb, f64, [load, f64, cb, 0]]],
                                ['set!', dres, [fadd, dres, [fmul, [load, f64, ca, 0], sb]]],
                                ['set!', nres, [fadd, nres, [fmul, sb, sb]]]
                            ],
                            ['set!', ca, ['ptr+', ca, 8]],
                            ['set!', cb, ['ptr+', cb, 8]],
                            ['set!', k, ['+', k, 1]]
                        ],
                        [ret, dres, nres]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_f64_dot_norm_sse",
            [[pa, ptr], [pb, ptr], [m, i64]],
            '->',
            [f64, f64],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        'let',
                        [
                            [d0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [d1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [n0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [n1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [ca, ptr, pa],
                            [cb, ptr, pb],
                            [k, i64, 0],
                            [lim4, i64, ['and', m, -4]],
                            [dres, f64, [f, 0.0]],
                            [nres, f64, [f, 0.0]]
                        ],
                        [
                            while,
                            ['<', k, lim4],
                            [
                                'let',
                                [[vb0, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                                ['set!', d0, [vadd, d0, [vmul, [vload, [vec, f64, 2], ca, 0], vb0]]],
                                ['set!', n0, [vadd, n0, [vmul, vb0, vb0]]]
                            ],
                            [
                                'let',
                                [[vb1, [vec, f64, 2], [vload, [vec, f64, 2], cb, 16]]],
                                ['set!', d1, [vadd, d1, [vmul, [vload, [vec, f64, 2], ca, 16], vb1]]],
                                ['set!', n1, [vadd, n1, [vmul, vb1, vb1]]]
                            ],
                            ['set!', ca, ['ptr+', ca, 32]],
                            ['set!', cb, ['ptr+', cb, 32]],
                            ['set!', k, ['+', k, 4]]
                        ],
                        ['set!', d0, [vadd, d0, d1]],
                        ['set!', n0, [vadd, n0, n1]],
                        [
                            'if',
                            ['<=', ['+', k, 2], m],
                            [
                                'let',
                                [[vb, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                                ['set!', d0, [vadd, d0, [vmul, [vload, [vec, f64, 2], ca, 0], vb]]],
                                ['set!', n0, [vadd, n0, [vmul, vb, vb]]],
                                ['set!', ca, ['ptr+', ca, 16]],
                                ['set!', cb, ['ptr+', cb, 16]],
                                ['set!', k, ['+', k, 2]]
                            ]
                        ],
                        ['set!', dres, [fadd, [vget, f64, d0, 0], [vget, f64, d0, 1]]],
                        ['set!', nres, [fadd, [vget, f64, n0, 0], [vget, f64, n0, 1]]],
                        [
                            'if',
                            ['<', k, m],
                            [
                                'let',
                                [[sb, f64, [load, f64, cb, 0]]],
                                ['set!', dres, [fadd, dres, [fmul, [load, f64, ca, 0], sb]]],
                                ['set!', nres, [fadd, nres, [fmul, sb, sb]]]
                            ]
                        ],
                        [ret, dres, nres]
                    ]
                ],
                [
                    aarch64,
                    [
                        'let',
                        [
                            [d0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [d1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [d2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [d3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [n0, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [n1, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [n2, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [n3, [vec, f64, 2], [vzero, [vec, f64, 2]]],
                            [ca, ptr, pa],
                            [cb, ptr, pb],
                            [k, i64, 0],
                            [lim8, i64, ['and', m, -8]],
                            [dres, f64, [f, 0.0]],
                            [nres, f64, [f, 0.0]]
                        ],
                        [
                            while,
                            ['<', k, lim8],
                            [
                                'let',
                                [[vb0, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                                ['set!', d0, [vfma, [vload, [vec, f64, 2], ca, 0], vb0, d0]],
                                ['set!', n0, [vfma, vb0, vb0, n0]]
                            ],
                            [
                                'let',
                                [[vb1, [vec, f64, 2], [vload, [vec, f64, 2], cb, 16]]],
                                ['set!', d1, [vfma, [vload, [vec, f64, 2], ca, 16], vb1, d1]],
                                ['set!', n1, [vfma, vb1, vb1, n1]]
                            ],
                            [
                                'let',
                                [[vb2, [vec, f64, 2], [vload, [vec, f64, 2], cb, 32]]],
                                ['set!', d2, [vfma, [vload, [vec, f64, 2], ca, 32], vb2, d2]],
                                ['set!', n2, [vfma, vb2, vb2, n2]]
                            ],
                            [
                                'let',
                                [[vb3, [vec, f64, 2], [vload, [vec, f64, 2], cb, 48]]],
                                ['set!', d3, [vfma, [vload, [vec, f64, 2], ca, 48], vb3, d3]],
                                ['set!', n3, [vfma, vb3, vb3, n3]]
                            ],
                            ['set!', ca, ['ptr+', ca, 64]],
                            ['set!', cb, ['ptr+', cb, 64]],
                            ['set!', k, ['+', k, 8]]
                        ],
                        ['set!', d0, [vadd, d0, d1]],
                        ['set!', d2, [vadd, d2, d3]],
                        ['set!', d0, [vadd, d0, d2]],
                        ['set!', n0, [vadd, n0, n1]],
                        ['set!', n2, [vadd, n2, n3]],
                        ['set!', n0, [vadd, n0, n2]],
                        [
                            while,
                            ['<=', ['+', k, 2], m],
                            [
                                'let',
                                [[vb, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]]],
                                ['set!', d0, [vfma, [vload, [vec, f64, 2], ca, 0], vb, d0]],
                                ['set!', n0, [vfma, vb, vb, n0]]
                            ],
                            ['set!', ca, ['ptr+', ca, 16]],
                            ['set!', cb, ['ptr+', cb, 16]],
                            ['set!', k, ['+', k, 2]]
                        ],
                        ['set!', dres, [fadd, [vget, f64, d0, 0], [vget, f64, d0, 1]]],
                        ['set!', nres, [fadd, [vget, f64, n0, 0], [vget, f64, n0, 1]]],
                        [
                            'if',
                            ['<', k, m],
                            [
                                'let',
                                [[sb, f64, [load, f64, cb, 0]]],
                                ['set!', dres, [fadd, dres, [fmul, [load, f64, ca, 0], sb]]],
                                ['set!', nres, [fadd, nres, [fmul, sb, sb]]]
                            ]
                        ],
                        [ret, dres, nres]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[ca, ptr, pa], [cb, ptr, pb], [k, i64, 0], [dres, f64, [f, 0.0]], [nres, f64, [f, 0.0]]],
                        [
                            while,
                            ['<', k, m],
                            [
                                'let',
                                [[sb, f64, [load, f64, cb, 0]]],
                                ['set!', dres, [fadd, dres, [fmul, [load, f64, ca, 0], sb]]],
                                ['set!', nres, [fadd, nres, [fmul, sb, sb]]]
                            ],
                            ['set!', ca, ['ptr+', ca, 8]],
                            ['set!', cb, ['ptr+', cb, 8]],
                            ['set!', k, ['+', k, 1]]
                        ],
                        [ret, dres, nres]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_f64_box2",
            [[x, f64], [y, f64]],
            '->',
            [val, val],
            [attrs, noguard],
            [
                'let*',
                [[cur, i64, ['hp-get']], [nxt, i64, ['+', cur, 32]]],
                [
                    'if',
                    ['u<=', nxt, ['hl-get']],
                    [
                        progn,
                        ['hp-set', nxt],
                        [
                            'let',
                            [[pp, ptr, ['i64->ptr', cur]]],
                            [store, i64, pp, 0, 4312],
                            [store, f64, pp, 8, x],
                            [store, i64, pp, 16, 4312],
                            [store, f64, pp, 24, y],
                            [ret, ['i64->val', ['or', cur, 5]], ['i64->val', ['or', ['+', cur, 16], 5]]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [xb, i64, ['f64->bits', x]],
                            [yb, i64, ['f64->bits', y]],
                            [p, i64, [call, "rt_alloc", 32]],
                            [pp, ptr, ['i64->ptr', p]]
                        ],
                        [store, i64, pp, 0, 4312],
                        [store, i64, pp, 8, xb],
                        [store, i64, pp, 16, 4312],
                        [store, i64, pp, 24, yb],
                        [ret, ['i64->val', ['or', p, 5]], ['i64->val', ['or', ['+', p, 16], 5]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_f64_dot_ptr",
            [[ap, val], [bp, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['!=', ['tc-load', sandbox], 0], ['call-void', "rt_w1s_chk_cap", 512]],
            [
                'let',
                [[wa, i64, ['val->i64', ap]], [wb, i64, ['val->i64', bp]], [wn, i64, ['val->i64', nv]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', wa, ['or', wb, wn]], 7], 0], ['>=', ['or', wa, wb], 0]],
                    [
                        'let',
                        [[n, i64, [sar, wn, 3]]],
                        [
                            'if',
                            ['or', ['<', n, 0], ['u>', n, 268435456]],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                        ],
                        ['if', ['==', n, 0], [tailcall, "rt_f64_box", [f, 0.0]]],
                        [
                            'let',
                            [[a, i64, [sar, wa, 3]], [b, i64, [sar, wb, 3]]],
                            [
                                'if',
                                ['or', ['==', a, 0], ['==', b, 0]],
                                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                            ],
                            [
                                'if',
                                ['and', ['>=', n, 4], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]],
                                [tailcall, "rt_f64_box", [call, "rt_pal_f64_dot_avx", ['i64->ptr', a], ['i64->ptr', b], n]],
                                [tailcall, "rt_f64_box", [call, "rt_pal_f64_dot_sse", ['i64->ptr', a], ['i64->ptr', b], n]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [a, i64, [call, "rt_ffi_val_to_u64", ap]],
                    [b, i64, [call, "rt_ffi_val_to_u64", bp]],
                    [n, i64, [call, "rt_ffi_val_to_i64", nv]]
                ],
                [
                    'if',
                    ['or', ['<', n, 0], ['u>', n, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                ['if', ['==', n, 0], [tailcall, "rt_f64_box", [f, 0.0]]],
                [
                    'if',
                    ['or', ['==', a, 0], ['==', b, 0]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['and', ['>=', n, 4], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]],
                    [tailcall, "rt_f64_box", [call, "rt_pal_f64_dot_avx", ['i64->ptr', a], ['i64->ptr', b], n]],
                    [tailcall, "rt_f64_box", [call, "rt_pal_f64_dot_sse", ['i64->ptr', a], ['i64->ptr', b], n]]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_f64_dot_norm_ptr",
            [[ap, val], [bp, val], [nv, val]],
            '->',
            [val, val],
            [attrs, noguard],
            ['if', ['!=', ['tc-load', sandbox], 0], ['call-void', "rt_w1s_chk_cap", 512]],
            [
                'let',
                [[wa, i64, ['val->i64', ap]], [wb, i64, ['val->i64', bp]], [wn, i64, ['val->i64', nv]]],
                [
                    'if',
                    ['and', ['==', ['and', ['or', wa, ['or', wb, wn]], 7], 0], ['>=', ['or', wa, wb], 0]],
                    [
                        'let',
                        [[n, i64, [sar, wn, 3]]],
                        [
                            'if',
                            ['or', ['<', n, 0], ['u>', n, 268435456]],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil], [nil]]]
                        ],
                        ['if', ['==', n, 0], [tailcall, "rt_pal_f64_box2", [f, 0.0], [f, 0.0]]],
                        [
                            'let',
                            [[a, i64, [sar, wa, 3]], [b, i64, [sar, wb, 3]]],
                            [
                                'if',
                                ['or', ['==', a, 0], ['==', b, 0]],
                                [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil], [nil]]]
                            ],
                            [
                                'if',
                                ['and', ['>=', n, 4], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]],
                                [
                                    'let-mv',
                                    [[d, f64], [n2, f64]],
                                    [call, "rt_pal_f64_dot_norm_avx", ['i64->ptr', a], ['i64->ptr', b], n],
                                    [tailcall, "rt_pal_f64_box2", d, n2]
                                ],
                                [
                                    'let-mv',
                                    [[d, f64], [n2, f64]],
                                    [call, "rt_pal_f64_dot_norm_sse", ['i64->ptr', a], ['i64->ptr', b], n],
                                    [tailcall, "rt_pal_f64_box2", d, n2]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [a, i64, [call, "rt_ffi_val_to_u64", ap]],
                    [b, i64, [call, "rt_ffi_val_to_u64", bp]],
                    [n, i64, [call, "rt_ffi_val_to_i64", nv]]
                ],
                [
                    'if',
                    ['or', ['<', n, 0], ['u>', n, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil], [nil]]]
                ],
                ['if', ['==', n, 0], [tailcall, "rt_pal_f64_box2", [f, 0.0], [f, 0.0]]],
                [
                    'if',
                    ['or', ['==', a, 0], ['==', b, 0]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil], [nil]]]
                ],
                [
                    'if',
                    ['and', ['>=', n, 4], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]],
                    [
                        'let-mv',
                        [[d, f64], [n2, f64]],
                        [call, "rt_pal_f64_dot_norm_avx", ['i64->ptr', a], ['i64->ptr', b], n],
                        [tailcall, "rt_pal_f64_box2", d, n2]
                    ],
                    [
                        'let-mv',
                        [[d, f64], [n2, f64]],
                        [call, "rt_pal_f64_dot_norm_sse", ['i64->ptr', a], ['i64->ptr', b], n],
                        [tailcall, "rt_pal_f64_box2", d, n2]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_alloc_buf",
            [[nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[n, i64, [call, "rt_ffi_val_to_i64", nv]]],
                [
                    'if',
                    ['or', ['<=', n, 0], ['u>', n, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [[sz, i64, ['and', ['+', n, 4095], -4096]], [m, i64, [call, "rt_pal_mmap_anon", sz]]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                    [tailcall, "rt_ffi_u64_to_val", m]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_free_buf",
            [[pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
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
                    ['or', ['<=', n, 0], ['u>', n, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[sz, i64, ['and', ['+', n, 4095], -4096]]],
                    [call, "rt_ffi_ptr_add_raw", p, sz],
                    [call, "rt_pal_munmap", p, sz],
                    [ret, [nil]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sys_fd_read_ptr",
            [[fdv, val], [pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let*',
                [
                    [fd, i64, [call, "rt_ffi_val_to_i64", fdv]],
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [n, i64, [call, "rt_ffi_val_to_i64", nv]]
                ],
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
                ['if', ['or', ['<', fd, 0], ['>', fd, 2147483647]], [tailcall, "rt_ffi_i64_to_val", -9]],
                ['if', ['==', n, 0], [tailcall, "rt_ffi_i64_to_val", 0]],
                [call, "rt_ffi_ptr_add_raw", p, n],
                [
                    'let',
                    [[r, i64, -4]],
                    [while, ['==', r, -4], ['set!', r, [call, "rt_pal_read", fd, p, n]]],
                    [tailcall, "rt_ffi_i64_to_val", r]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sys_fd_read_exact_ptr",
            [[fdv, val], [pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let*',
                [
                    [fd, i64, [call, "rt_ffi_val_to_i64", fdv]],
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [n, i64, [call, "rt_ffi_val_to_i64", nv]]
                ],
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
                ['if', ['or', ['<', fd, 0], ['>', fd, 2147483647]], [tailcall, "rt_ffi_i64_to_val", -9]],
                ['if', ['==', n, 0], [tailcall, "rt_ffi_i64_to_val", 0]],
                [call, "rt_ffi_ptr_add_raw", p, n],
                [
                    'let',
                    [[got, i64, 0]],
                    [
                        while,
                        ['<', got, n],
                        [
                            'let',
                            [[r, i64, [call, "rt_pal_read", fd, ['+', p, got], ['-', n, got]]]],
                            ['if', ['==', r, -4], [continue]],
                            ['if', ['<', r, 0], [tailcall, "rt_ffi_i64_to_val", r]],
                            [
                                'if',
                                ['==', r, 0],
                                ['if', ['==', got, 0], [tailcall, "rt_ffi_i64_to_val", 0], [tailcall, "rt_ffi_i64_to_val", -1]]
                            ],
                            ['set!', got, ['+', got, r]]
                        ]
                    ],
                    [tailcall, "rt_ffi_i64_to_val", got]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sys_fd_write_ptr",
            [[fdv, val], [pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let*',
                [
                    [fd, i64, [call, "rt_ffi_val_to_i64", fdv]],
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [n, i64, [call, "rt_ffi_val_to_i64", nv]]
                ],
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
                ['if', ['or', ['<', fd, 0], ['>', fd, 2147483647]], [tailcall, "rt_ffi_i64_to_val", -9]],
                ['if', ['==', n, 0], [tailcall, "rt_ffi_i64_to_val", 0]],
                [call, "rt_ffi_ptr_add_raw", p, n],
                [
                    'let',
                    [[sent, i64, 0]],
                    [
                        while,
                        ['<', sent, n],
                        [
                            'let',
                            [[w, i64, [call, "rt_pal_write", fd, ['+', p, sent], ['-', n, sent]]]],
                            ['if', ['==', w, -4], [continue]],
                            ['if', ['<', w, 0], [tailcall, "rt_ffi_i64_to_val", w]],
                            ['if', ['==', w, 0], [tailcall, "rt_ffi_i64_to_val", -5]],
                            ['set!', sent, ['+', sent, w]]
                        ]
                    ],
                    [tailcall, "rt_ffi_i64_to_val", sent]
                ]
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
            "rt_lib_free_scratch",
            [[sc, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['if', ['==', sc, 0], [ret]],
            [
                'let',
                [
                    [ns, i64, [load, i64, ['i64->ptr', sc], 0]],
                    [nsz, i64, [load, i64, ['i64->ptr', sc], 16]],
                    [os, i64, [load, i64, ['i64->ptr', sc], 24]],
                    [oe, i64, [load, i64, ['i64->ptr', sc], 32]],
                    [rb, i64, [load, i64, ['i64->ptr', sc], 48]],
                    [rcap, i64, [load, i64, ['i64->ptr', sc], 56]],
                    [nc, i64, [load, i64, ['i64->ptr', ['+', sc, 2152]], 0]]
                ],
                ['if', ['and', ['!=', ns, 0], ['>', nsz, 0]], ['call-void', "rt_pal_munmap_raw", ns, nsz]],
                [
                    'if',
                    ['and', ['!=', os, 0], ['u>', oe, os]],
                    ['call-void', "rt_pal_munmap_raw", os, ['-', oe, os]]
                ],
                [
                    'if',
                    ['and', ['!=', rb, 0], ['>', rcap, 0]],
                    ['call-void', "rt_pal_munmap_raw", rb, [shl, rcap, 3]]
                ],
                ['if', ['u>', nc, 64], ['set!', nc, 64]],
                [
                    'let',
                    [[ci, i64, 0]],
                    [
                        while,
                        ['<', ci, nc],
                        [
                            'let*',
                            [[slot, i64, ['+', ['+', sc, 2160], [shl, ci, 3]]], [ch, i64, [load, i64, ['i64->ptr', slot], 0]]],
                            [
                                'if',
                                ['!=', ch, 0],
                                [progn, [store, i64, ['i64->ptr', slot], 0, 0], ['call-void', "rt_pal_munmap_raw", ch, 16384]]
                            ]
                        ],
                        ['set!', ci, ['+', ci, 1]]
                    ]
                ],
                [store, i64, ['i64->ptr', sc], 0, 0],
                [store, i64, ['i64->ptr', sc], 8, 0],
                [store, i64, ['i64->ptr', sc], 24, 0],
                [store, i64, ['i64->ptr', sc], 32, 0],
                [store, i64, ['i64->ptr', sc], 48, 0],
                [store, i64, ['i64->ptr', sc], 56, 0],
                [store, i64, ['i64->ptr', ['+', sc, 2136]], 0, 0],
                [store, i64, ['i64->ptr', ['+', sc, 2144]], 0, 0],
                [store, i64, ['i64->ptr', ['+', sc, 2152]], 0, 0]
            ]
        ],
        [
            routine,
            "rt_lib_release_msgs",
            [[head, i64]],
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
                        [[cur, i64, head], [oh, ptr, ['i64->ptr', ['sym-addr', "rt_lib_orphan_msgs"]]]],
                        [
                            while,
                            ['and', ['!=', cur, 0], ['!=', cur, 1]],
                            [
                                'let',
                                [
                                    [nxt, i64, [load, i64, ['i64->ptr', cur], 0]],
                                    [fl, i64, [load, i64, ['i64->ptr', cur], 16]],
                                    [ab, i64, [load, i64, ['i64->ptr', cur], 8]]
                                ],
                                [
                                    'if',
                                    ['!=', ['and', fl, 3746994889972252672], 0],
                                    [
                                        'let',
                                        [[done, i64, 0]],
                                        [
                                            while,
                                            ['==', done, 0],
                                            [
                                                'let',
                                                [[old, i64, ['load-acq', i64, oh, 0]]],
                                                [store, i64, ['i64->ptr', cur], 0, old],
                                                ['let-mv', [[o2, i64], [ok, b1]], [cas, i64, oh, 0, old, cur], ['if', ok, ['set!', done, 1]]]
                                            ]
                                        ]
                                    ],
                                    ['if', ['>', ab, 0], ['call-void', "rt_pal_munmap_raw", cur, ab]]
                                ],
                                ['set!', cur, nxt]
                            ]
                        ]
                    ],
                    [ret]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_drain_orphans",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[oh, ptr, ['i64->ptr', ['sym-addr', "rt_lib_orphan_msgs"]]]],
                        ['if', ['==', ['load-acq', i64, oh, 0], 0], [ret]],
                        [
                            'let',
                            [[cur, i64, [xchg, i64, oh, 0, 0]]],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                    ['call-void', "rt_w2p_msg_free", cur],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ]
                    ],
                    [ret]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_free_orphans_raw",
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
                        [
                            [cur, i64, [xchg, i64, ['i64->ptr', ['sym-addr', "rt_lib_orphan_msgs"]], 0, 0]],
                            [nsz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]]
                        ],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [ab, i64, [load, i64, ['i64->ptr', cur], 8]]],
                                ['if', ['>=', ab, nsz], ['call-void', "rt_pal_munmap_raw", cur, ab]],
                                ['set!', cur, nxt]
                            ]
                        ]
                    ],
                    [ret]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_actor_detach",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    portable,
                    ['if', ['==', act, 0], [ret]],
                    [
                        'let*',
                        [
                            [ap, ptr, ['i64->ptr', act]],
                            [lid, i64, ['and', [load, i64, ap, 0], 4294967295]],
                            [alp, ptr, ['i64->ptr', ['sym-addr', "rt_actor_lock"]]],
                            [slot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, ['and', lid, 1023], 3]]]],
                            [mlp, ptr, ['i64->ptr', ['+', act, 48]]]
                        ],
                        [while, ['!=', [xchg, i64, alp, 0, 1], 0], ['spin-hint']],
                        [
                            'let',
                            [[cur, i64, [load, i64, slot, 0]], [prev, i64, 0]],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [[nxt, i64, [load, i64, ['i64->ptr', cur], 8]]],
                                    [
                                        'if',
                                        ['==', cur, act],
                                        [
                                            progn,
                                            [
                                                'if',
                                                ['==', prev, 0],
                                                ['store-rel', i64, slot, 0, nxt],
                                                ['store-rel', i64, ['i64->ptr', prev], 8, nxt]
                                            ],
                                            [break]
                                        ]
                                    ],
                                    ['set!', prev, cur],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ],
                        ['store-rel', i64, alp, 0, 0],
                        [while, ['!=', [xchg, i64, mlp, 0, 1], 0], ['spin-hint']],
                        ['store-rel', i64, ap, 40, 0],
                        ['store-rel', i64, mlp, 0, 0],
                        [
                            'let',
                            [[stash, i64, [load, i64, ap, 24]]],
                            [store, i64, ap, 24, 0],
                            ['call-void', "rt_lib_release_msgs", stash]
                        ],
                        ['call-void', "rt_lib_release_msgs", [xchg, i64, ap, 16, 1]]
                    ],
                    [ret]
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
            [
                'if',
                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70048]], 0], 0],
                [
                    progn,
                    [store, i64, ['i64->ptr', ['+', tc, 70048]], 0, 0],
                    ['call-void', "rt_lib_err_active_add", -1]
                ]
            ],
            [
                'let',
                [[act, i64, [load, i64, ['i64->ptr', ['+', tc, 264]], 0]]],
                [
                    'if',
                    ['and', ['!=', act, 0], ['!=', ['load-acq', i64, ['i64->ptr', act], 40], 0]],
                    ['call-void', "rt_lib_actor_detach", act]
                ],
                [store, i64, ['i64->ptr', ['+', tc, 264]], 0, 0]
            ],
            [
                'let',
                [[cur, i64, [load, i64, ['i64->ptr', ['+', tc, 70064]], 0]]],
                [store, i64, ['i64->ptr', ['+', tc, 70064]], 0, 0],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]], [sz, i64, [load, i64, ['i64->ptr', cur], 8]]],
                        ['if', ['!=', sz, 0], ['call-void', "rt_pal_munmap_raw", cur, sz]],
                        ['set!', cur, nxt]
                    ]
                ]
            ],
            ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
            ['call-void', "rt_w1s_fut_weak_release_all", tc, 1],
            ['call-void', "rt_lib_free_scratch", [load, i64, ['i64->ptr', ['+', tc, 69640]], 0]],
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
            [[argc, i64], [argv, i64], [nursery_bytes, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[nur, i64, [call, "rt_pal_mmap_anon_raw", nursery_bytes]]],
                ['if', ['or', ['<=', nur, 0], ['u>', nur, -4096]], ['call-void', "rt_pal_exit", 1]],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_semi_size"]], 0, nursery_bytes],
                [
                    'let',
                    [['end', i64, ['+', nur, nursery_bytes]]],
                    ['tc-store', 'nursery-start', nur],
                    ['tc-store', 'nursery-end', 'end'],
                    ['tc-store', 'nursery-size', nursery_bytes],
                    ['tc-store', 'semi-size', nursery_bytes],
                    ['tc-store', 'ffi-saved-hp', nur],
                    ['tc-store', 'ffi-saved-hl', 'end'],
                    ['hp-set', nur],
                    ['hl-set', 'end']
                ],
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
                ['tc-store', 'ffi-saved-hl', ['hl-get']],
                ['tc-store', 'ffi-tramp-prev', 1]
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
            "rt_lib_release_globals",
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
                    ['call-void', "rt_lib_free_orphans_raw"],
                    ['call-void', "rt_lib_free_perm_slabs"],
                    ['call-void', "rt_pal_futex_table_destroy"],
                    [ret]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_init_rollback",
            [[itc, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, -1]],
                ['acr-lib', [tailcall, "rt_acr_lib_init_rollback", itc]],
                [
                    portable,
                    [
                        'let',
                        [[src, i64, [call, "rt_lib_stop_threads"]]],
                        ['if', ['!=', itc, 0], ['call-void', "rt_lib_tc_free", itc]],
                        ['if', ['!=', src, 0], [ret, -3]],
                        ['call-void', "rt_lib_release_globals"],
                        [ret, -1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_do_init",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, -1]],
                [
                    portable,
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
                                    [ret, [call, "rt_lib_init_rollback", itc]]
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
                                    sext,
                                    i64,
                                    [
                                        trunc,
                                        i32,
                                        [
                                            'call-ext-raw',
                                            "pthread_key_create",
                                            0,
                                            ['sym-addr', "rt_lib_tc_key"],
                                            ['sym-addr', "rt_lib_tc_destroy"]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', krc, 0],
                            [
                                progn,
                                [
                                    'call-void',
                                    "rt_lib_set_init_err",
                                    ['+', ['-', ['val->i64', [data, "rt_d_lib_init_fail"]], 2], 16]
                                ],
                                [ret, [call, "rt_lib_init_rollback", 0]]
                            ]
                        ]
                    ],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ensure_init",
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
                        [[spins, i64, 0]],
                        [
                            while,
                            ['==', 1, 1],
                            ['call-void', "rt_lib_lock_acquire"],
                            [
                                'let',
                                [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                                ['if', ['==', st, 1], [progn, ['call-void', "rt_lib_lock_release"], [ret, 0]]],
                                [
                                    'if',
                                    ['==', st, 0],
                                    [
                                        progn,
                                        [
                                            store,
                                            i64,
                                            ['i64->ptr', ['sym-addr', "rt_lib_init_owner"]],
                                            0,
                                            ['call-ext-raw', "pthread_self", 0]
                                        ],
                                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 2],
                                        ['call-void', "rt_lib_lock_release"],
                                        [
                                            'let',
                                            [[rc, i64, [call, "rt_lib_do_init"]]],
                                            ['call-void', "rt_lib_lock_acquire"],
                                            [store, i64, ['i64->ptr', ['sym-addr', "rt_lib_init_owner"]], 0, 0],
                                            [
                                                'if',
                                                ['==', rc, 0],
                                                [
                                                    progn,
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0, 1],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0, 1],
                                                    [store, i8, ['i64->ptr', ['sym-addr', "rt_lib_init_errbuf"]], 0, [trunc, i8, 0]],
                                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 1]
                                                ],
                                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, rc]
                                            ],
                                            ['call-void', "rt_lib_lock_release"],
                                            [ret, ['if', ['==', rc, 0], 0, -1]]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', st, 2],
                                    [
                                        progn,
                                        [
                                            'if',
                                            [
                                                '==',
                                                [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_init_owner"]], 0],
                                                ['call-ext-raw', "pthread_self", 0]
                                            ],
                                            [
                                                progn,
                                                [
                                                    'call-void',
                                                    "rt_lib_set_init_err",
                                                    ['+', ['-', ['val->i64', [data, "rt_d_lib_init_reent"]], 2], 16]
                                                ],
                                                ['call-void', "rt_lib_lock_release"],
                                                [ret, -1]
                                            ]
                                        ],
                                        ['call-void', "rt_lib_lock_release"],
                                        ['if', ['<', spins, 64], ['spin-hint'], ['call-void', "rt_pal_sched_yield_raw"]],
                                        ['set!', spins, ['+', spins, 1]],
                                        [continue]
                                    ]
                                ],
                                [
                                    'if',
                                    ['or', ['==', st, -2], ['==', st, 3]],
                                    [
                                        'call-void',
                                        "rt_lib_set_init_err",
                                        ['+', ['-', ['val->i64', [data, "rt_d_lib_shutdown_msg"]], 2], 16]
                                    ]
                                ],
                                ['call-void', "rt_lib_lock_release"],
                                [ret, -1]
                            ]
                        ],
                        [ret, -1]
                    ]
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
            [tailcall, "rt_lib_ensure_init"]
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
                    ['if', ['!=', [call, "rt_lib_ensure_init"], 0], [ret, 0]],
                    ['call-void', "rt_lib_lock_acquire"],
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                        [
                            progn,
                            [
                                'call-void',
                                "rt_lib_set_init_err",
                                ['+', ['-', ['val->i64', [data, "rt_d_lib_stopping_msg"]], 2], 16]
                            ],
                            ['call-void', "rt_lib_lock_release"],
                            [ret, 0]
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
                                [[src, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_setspecific", 0, key, tc]]]]],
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
                            [
                                'or',
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70040]], 0], 0],
                                ['!=', [load, i64, ['i64->ptr', ['+', tc, 70072]], 0], 0]
                            ],
                            [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                        ],
                        [
                            'let',
                            [[rc, i64, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_setspecific", 0, key, 0]]]]],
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
            "rt_pal_sched_yield_raw",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [impl, [apple, ['call-ext-raw-void', "sched_yield", 0]], [portable, ['sys-void', sched_yield]]]
        ],
        [
            routine,
            "rt_lib_thr_key_set",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [store, i64, ['i64->ptr', ['+', tc, 70072]], 0, 1],
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 1],
                        [
                            'call-ext-raw-void',
                            "pthread_setspecific",
                            0,
                            [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0],
                            tc
                        ]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_thr_key_clear",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        'let',
                        [[st, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0]]],
                        [
                            'if',
                            ['or', ['==', st, 1], ['==', st, 3]],
                            [
                                'let',
                                [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                                [
                                    'if',
                                    ['==', ['call-ext-raw', "pthread_getspecific", 0, key], tc],
                                    ['call-ext-raw-void', "pthread_setspecific", 0, key, 0]
                                ]
                            ]
                        ]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_stop_check",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                        ['call-void', "rt_fatal_str", [data, "rt_d_lib_stopping_msg"]]
                    ],
                    [ret]
                ],
                [
                    apple,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                        ['call-void', "rt_fatal_str", [data, "rt_d_lib_stopping_msg"]]
                    ],
                    [ret]
                ],
                [
                    android,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                        ['call-void', "rt_fatal_str", [data, "rt_d_lib_stopping_msg"]]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_wake_actors",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        'let',
                        [
                            [alp, i64, ['sym-addr', "rt_actor_lock"]],
                            [bkts, i64, ['sym-addr', "rt_actor_buckets"]],
                            [b, i64, 0]
                        ],
                        [while, ['!=', [xchg, i64, ['i64->ptr', alp], 0, 1], 0], ['spin-hint']],
                        [
                            while,
                            ['<', b, 1024],
                            [
                                'let',
                                [[cur, i64, ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, b, 3]]], 0]]],
                                [
                                    while,
                                    ['!=', cur, 0],
                                    [xadd, i64, ['i64->ptr', cur], 32, 2],
                                    ['sys-void', futex, ['+', cur, 32], 129, 2147483647, 0, 0, 0],
                                    ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 8]]
                                ]
                            ],
                            ['set!', b, ['+', b, 1]]
                        ],
                        ['store-rel', i64, ['i64->ptr', alp], 0, 0]
                    ],
                    [ret]
                ],
                [
                    android,
                    [
                        'let',
                        [
                            [alp, i64, ['sym-addr', "rt_actor_lock"]],
                            [bkts, i64, ['sym-addr', "rt_actor_buckets"]],
                            [b, i64, 0]
                        ],
                        [while, ['!=', [xchg, i64, ['i64->ptr', alp], 0, 1], 0], ['spin-hint']],
                        [
                            while,
                            ['<', b, 1024],
                            [
                                'let',
                                [[cur, i64, ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, b, 3]]], 0]]],
                                [
                                    while,
                                    ['!=', cur, 0],
                                    [xadd, i64, ['i64->ptr', cur], 32, 2],
                                    ['sys-void', futex, ['+', cur, 32], 129, 2147483647, 0, 0, 0],
                                    ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 8]]
                                ]
                            ],
                            ['set!', b, ['+', b, 1]]
                        ],
                        ['store-rel', i64, ['i64->ptr', alp], 0, 0]
                    ],
                    [ret]
                ],
                [
                    apple,
                    [
                        'let',
                        [
                            [alp, i64, ['sym-addr', "rt_actor_lock"]],
                            [bkts, i64, ['sym-addr', "rt_actor_buckets"]],
                            [b, i64, 0]
                        ],
                        [while, ['!=', [xchg, i64, ['i64->ptr', alp], 0, 1], 0], ['spin-hint']],
                        [
                            while,
                            ['<', b, 1024],
                            [
                                'let',
                                [[cur, i64, ['load-acq', i64, ['i64->ptr', ['+', bkts, [shl, b, 3]]], 0]]],
                                [
                                    while,
                                    ['!=', cur, 0],
                                    [xadd, i64, ['i64->ptr', cur], 32, 2],
                                    ['call-void', "rt_pal_futex_wake", ['+', cur, 32], 2147483647],
                                    ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 8]]
                                ]
                            ],
                            ['set!', b, ['+', b, 1]]
                        ],
                        ['store-rel', i64, ['i64->ptr', alp], 0, 0]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_evict_handshakes",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        'let',
                        [[slots, i64, ['sym-addr', "rt_hs_slots"]], [e_bit, i64, [shl, 1, 40]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, 32],
                            [
                                'let*',
                                [[sp, i64, ['+', slots, [shl, i, 3]]], [cur, i64, ['load-acq', i64, ['i64->ptr', sp], 0]]],
                                [
                                    'if',
                                    ['and', ['!=', cur, 0], ['u<', cur, e_bit]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', sp], 0, cur, ['or', cur, e_bit]],
                                        [
                                            'if',
                                            ok,
                                            [
                                                progn,
                                                ['sys-void', shutdown, ['-', cur, 1], 2],
                                                ['store-rel', i64, ['i64->ptr', sp], 0, ['or', cur, [shl, 1, 41]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret]
                ],
                [
                    android,
                    [
                        'let',
                        [[slots, i64, ['sym-addr', "rt_hs_slots"]], [e_bit, i64, [shl, 1, 40]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, 32],
                            [
                                'let*',
                                [[sp, i64, ['+', slots, [shl, i, 3]]], [cur, i64, ['load-acq', i64, ['i64->ptr', sp], 0]]],
                                [
                                    'if',
                                    ['and', ['!=', cur, 0], ['u<', cur, e_bit]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', sp], 0, cur, ['or', cur, e_bit]],
                                        [
                                            'if',
                                            ok,
                                            [
                                                progn,
                                                ['sys-void', shutdown, ['-', cur, 1], 2],
                                                ['store-rel', i64, ['i64->ptr', sp], 0, ['or', cur, [shl, 1, 41]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret]
                ],
                [
                    apple,
                    [
                        'let',
                        [[slots, i64, ['sym-addr', "rt_hs_slots"]], [e_bit, i64, [shl, 1, 40]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, 32],
                            [
                                'let*',
                                [[sp, i64, ['+', slots, [shl, i, 3]]], [cur, i64, ['load-acq', i64, ['i64->ptr', sp], 0]]],
                                [
                                    'if',
                                    ['and', ['!=', cur, 0], ['u<', cur, e_bit]],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, ['i64->ptr', sp], 0, cur, ['or', cur, e_bit]],
                                        [
                                            'if',
                                            ok,
                                            [
                                                progn,
                                                ['sys-void', shutdown, ['-', cur, 1], 2],
                                                ['store-rel', i64, ['i64->ptr', sp], 0, ['or', cur, [shl, 1, 41]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_reap_all",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        'let',
                        [
                            [lk, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_lock"]]],
                            [hd, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_head"]]]
                        ],
                        [while, ['!=', [xchg, i64, lk, 0, 1], 0], ['spin-hint']],
                        [
                            'let',
                            [[cur, i64, [load, i64, hd, 0]]],
                            [store, i64, hd, 0, 0],
                            ['store-rel', i64, lk, 0, 0],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [
                                        [nxt, i64, [load, i64, ['i64->ptr', cur], 32]],
                                        [sb, i64, [load, i64, ['i64->ptr', cur], 0]],
                                        [ssz, i64, [load, i64, ['i64->ptr', cur], 8]],
                                        [tc, i64, [load, i64, ['i64->ptr', cur], 16]],
                                        [h, i64, [load, i64, ['i64->ptr', cur], 24]]
                                    ],
                                    ['call-void', "rt_pal_thread_join", h],
                                    ['if', ['!=', tc, 0], ['call-void', "rt_lib_tc_free", tc]],
                                    ['if', ['and', ['!=', sb, 0], ['>', ssz, 0]], ['call-void', "rt_pal_munmap_raw", sb, ssz]],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ]
                    ],
                    [ret]
                ],
                [
                    apple,
                    [
                        'let',
                        [
                            [lk, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_lock"]]],
                            [hd, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_head"]]]
                        ],
                        [while, ['!=', [xchg, i64, lk, 0, 1], 0], ['spin-hint']],
                        [
                            'let',
                            [[cur, i64, [load, i64, hd, 0]]],
                            [store, i64, hd, 0, 0],
                            ['store-rel', i64, lk, 0, 0],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [
                                        [nxt, i64, [load, i64, ['i64->ptr', cur], 32]],
                                        [sb, i64, [load, i64, ['i64->ptr', cur], 0]],
                                        [ssz, i64, [load, i64, ['i64->ptr', cur], 8]],
                                        [tc, i64, [load, i64, ['i64->ptr', cur], 16]],
                                        [h, i64, [load, i64, ['i64->ptr', cur], 24]]
                                    ],
                                    ['call-void', "rt_pal_thread_join", h],
                                    [
                                        'if',
                                        ['and', ['>=', h, 0], ['!=', tc, 0]],
                                        [
                                            while,
                                            ['==', ['load-acq', i64, ['i64->ptr', ['+', tc, 192]], 0], 0],
                                            ['call-void', "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    ['if', ['!=', tc, 0], ['call-void', "rt_lib_tc_free", tc]],
                                    ['if', ['and', ['!=', sb, 0], ['>', ssz, 0]], ['call-void', "rt_pal_munmap_raw", sb, ssz]],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ]
                    ],
                    [ret]
                ],
                [
                    android,
                    [
                        'let',
                        [
                            [lk, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_lock"]]],
                            [hd, ptr, ['i64->ptr', ['sym-addr', "rt_dead_thr_head"]]]
                        ],
                        [while, ['!=', [xchg, i64, lk, 0, 1], 0], ['spin-hint']],
                        [
                            'let',
                            [[cur, i64, [load, i64, hd, 0]]],
                            [store, i64, hd, 0, 0],
                            ['store-rel', i64, lk, 0, 0],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'let',
                                    [
                                        [nxt, i64, [load, i64, ['i64->ptr', cur], 32]],
                                        [sb, i64, [load, i64, ['i64->ptr', cur], 0]],
                                        [ssz, i64, [load, i64, ['i64->ptr', cur], 8]],
                                        [tc, i64, [load, i64, ['i64->ptr', cur], 16]],
                                        [h, i64, [load, i64, ['i64->ptr', cur], 24]]
                                    ],
                                    ['call-void', "rt_pal_thread_join", h],
                                    [
                                        'if',
                                        ['and', ['>=', h, 0], ['!=', tc, 0]],
                                        [
                                            while,
                                            ['==', ['load-acq', i64, ['i64->ptr', ['+', tc, 192]], 0], 0],
                                            ['call-void', "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    ['if', ['!=', tc, 0], ['call-void', "rt_lib_tc_free", tc]],
                                    ['if', ['and', ['!=', sb, 0], ['>', ssz, 0]], ['call-void', "rt_pal_munmap_raw", sb, ssz]],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ]
                    ],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_free_msg_slabs",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [
                    [hd, i64, ['sym-addr', "rt_msg_slab_head"]],
                    [nsz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]],
                    [cur, i64, 0]
                ],
                ['set!', cur, [load, i64, ['i64->ptr', hd], 0]],
                [store, i64, ['i64->ptr', hd], 0, 0],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_msg_slab_cnt"]], 0, 0],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                        ['call-void', "rt_pal_munmap_raw", cur, nsz],
                        ['set!', cur, nxt]
                    ]
                ],
                [ret]
            ]
        ],
        [
            routine,
            "rt_lib_free_xf_blks",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[cls, i64, 0]],
                [
                    while,
                    ['<', cls, 5],
                    [
                        'let*',
                        [
                            [hd, i64, ['+', ['sym-addr', "rt_xf_blk_head"], [shl, cls, 3]]],
                            [bytes, i64, [shl, 65536, [shl, cls, 1]]],
                            [cur, i64, [load, i64, ['i64->ptr', hd], 0]]
                        ],
                        [store, i64, ['i64->ptr', hd], 0, 0],
                        [store, i64, ['i64->ptr', ['+', ['sym-addr', "rt_xf_blk_cnt"], [shl, cls, 3]]], 0, 0],
                        [
                            while,
                            ['!=', cur, 0],
                            [
                                'let',
                                [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                ['call-void', "rt_pal_munmap_raw", cur, bytes],
                                ['set!', cur, nxt]
                            ]
                        ]
                    ],
                    ['set!', cls, ['+', cls, 1]]
                ],
                [ret]
            ]
        ],
        [
            routine,
            "rt_lib_stop_pool",
            nil,
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret]],
                [
                    linux,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0],
                        [
                            'let',
                            [
                                [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]],
                                [tab, i64, ['sym-addr', "rt_lib_pool_thr"]],
                                [i, i64, 0]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 1],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                            ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 129, 2147483647, 0, 0, 0],
                            ['if', ['>', nw, 8], ['set!', nw, 8]],
                            [
                                while,
                                ['<', i, nw],
                                [
                                    'let*',
                                    [
                                        [ep, i64, ['+', tab, [shl, i, 4]]],
                                        [h, i64, [load, i64, ['i64->ptr', ep], 0]],
                                        [tc, i64, [load, i64, ['i64->ptr', ep], 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', h, 0],
                                        [
                                            progn,
                                            ['call-void', "rt_pal_thread_join", h],
                                            ['call-void', "rt_lib_tc_free", tc],
                                            ['call-void', "rt_pal_munmap_raw", ['-', tc, 2097152], 2097152]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ep], 0, 0],
                                    [store, i64, ['i64->ptr', ep], 8, 0]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        'let',
                        [[sc, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]]],
                        ['call-void', "rt_lib_free_scratch", sc],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    ['call-void', "rt_lib_free_msg_slabs"],
                    ['call-void', "rt_lib_free_xf_blks"],
                    [ret]
                ],
                [
                    apple,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0],
                        [
                            'let',
                            [
                                [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]],
                                [tab, i64, ['sym-addr', "rt_lib_pool_thr"]],
                                [i, i64, 0]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 1],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                            ['call-void', "rt_pal_futex_wake", ['sym-addr', "rt_pool_wake_seq"], 2147483647],
                            ['if', ['>', nw, 8], ['set!', nw, 8]],
                            [
                                while,
                                ['<', i, nw],
                                [
                                    'let*',
                                    [
                                        [ep, i64, ['+', tab, [shl, i, 4]]],
                                        [h, i64, [load, i64, ['i64->ptr', ep], 0]],
                                        [tc, i64, [load, i64, ['i64->ptr', ep], 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', h, 0],
                                        [
                                            progn,
                                            ['call-void', "rt_pal_thread_join", h],
                                            ['call-void', "rt_lib_tc_free", tc],
                                            ['call-void', "rt_pal_munmap_raw", ['-', tc, 2097152], 2097152]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ep], 0, 0],
                                    [store, i64, ['i64->ptr', ep], 8, 0]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        'let',
                        [[sc, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]]],
                        ['call-void', "rt_lib_free_scratch", sc],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    ['call-void', "rt_lib_free_msg_slabs"],
                    ['call-void', "rt_lib_free_xf_blks"],
                    [ret]
                ],
                [
                    android,
                    [
                        'if',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0],
                        [
                            'let',
                            [
                                [nw, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0]],
                                [tab, i64, ['sym-addr', "rt_lib_pool_thr"]],
                                [i, i64, 0]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 1],
                            [xadd, i64, ['i64->ptr', ['sym-addr', "rt_pool_wake_seq"]], 0, 1],
                            ['sys-void', futex, ['sym-addr', "rt_pool_wake_seq"], 129, 2147483647, 0, 0, 0],
                            ['if', ['>', nw, 8], ['set!', nw, 8]],
                            [
                                while,
                                ['<', i, nw],
                                [
                                    'let*',
                                    [
                                        [ep, i64, ['+', tab, [shl, i, 4]]],
                                        [h, i64, [load, i64, ['i64->ptr', ep], 0]],
                                        [tc, i64, [load, i64, ['i64->ptr', ep], 8]]
                                    ],
                                    [
                                        'if',
                                        ['!=', h, 0],
                                        [
                                            progn,
                                            ['call-void', "rt_pal_thread_join", h],
                                            ['call-void', "rt_lib_tc_free", tc],
                                            ['call-void', "rt_pal_munmap_raw", ['-', tc, 2097152], 2097152]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ep], 0, 0],
                                    [store, i64, ['i64->ptr', ep], 8, 0]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_nworkers"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0, 0],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        'let',
                        [[sc, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0]]],
                        ['call-void', "rt_lib_free_scratch", sc],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    ['call-void', "rt_lib_free_msg_slabs"],
                    ['call-void', "rt_lib_free_xf_blks"],
                    [ret]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_lib_stop_threads",
            nil,
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [static, [ret, 0]],
                [
                    linux,
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 1],
                    ['call-void', "rt_lib_wake_actors"],
                    [
                        'let',
                        [[lfd, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        ['if', ['>=', lfd, 0], ['sys-void', shutdown, lfd, 2]]
                    ],
                    ['call-void', "rt_lib_evict_handshakes"],
                    [
                        'let',
                        [[waited, i64, 0], [ts, i64, ['ptr->i64', [alloca, 16]]]],
                        [store, i64, ['i64->ptr', ts], 0, 0],
                        [store, i64, ['i64->ptr', ts], 8, 1000000],
                        [
                            while,
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                            [
                                'if',
                                ['>=', waited, 5000],
                                [progn, ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0], [ret, -1]]
                            ],
                            [
                                'if',
                                ['==', ['and', waited, 63], 0],
                                [progn, ['call-void', "rt_lib_wake_actors"], ['call-void', "rt_lib_evict_handshakes"]]
                            ],
                            ['sys-void', nanosleep, ts, 0],
                            ['set!', waited, ['+', waited, 1]]
                        ]
                    ],
                    ['call-void', "rt_lib_reap_all"],
                    [
                        'let',
                        [[lfd2, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        [
                            'if',
                            ['>=', lfd2, 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                                ['sys-void', close, lfd2]
                            ]
                        ]
                    ],
                    ['call-void', "rt_lib_stop_pool"],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0],
                    [ret, 0]
                ],
                [
                    apple,
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 1],
                    ['call-void', "rt_lib_wake_actors"],
                    [
                        'let',
                        [[lfd, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        ['if', ['>=', lfd, 0], ['sys-void', shutdown, lfd, 2]]
                    ],
                    ['call-void', "rt_lib_evict_handshakes"],
                    [
                        'let',
                        [[waited, i64, 0], [ts, i64, ['ptr->i64', [alloca, 16]]]],
                        [store, i64, ['i64->ptr', ts], 0, 0],
                        [store, i64, ['i64->ptr', ts], 8, 1000000],
                        [
                            while,
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                            [
                                'if',
                                ['>=', waited, 5000],
                                [progn, ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0], [ret, -1]]
                            ],
                            [
                                'if',
                                ['==', ['and', waited, 63], 0],
                                [progn, ['call-void', "rt_lib_wake_actors"], ['call-void', "rt_lib_evict_handshakes"]]
                            ],
                            ['sys-void', nanosleep, ts, 0],
                            ['set!', waited, ['+', waited, 1]]
                        ]
                    ],
                    ['call-void', "rt_lib_reap_all"],
                    [
                        'let',
                        [[lfd2, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        [
                            'if',
                            ['>=', lfd2, 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                                ['sys-void', close, lfd2]
                            ]
                        ]
                    ],
                    ['call-void', "rt_lib_stop_pool"],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0],
                    [ret, 0]
                ],
                [
                    android,
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 1],
                    ['call-void', "rt_lib_wake_actors"],
                    [
                        'let',
                        [[lfd, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        ['if', ['>=', lfd, 0], ['sys-void', shutdown, lfd, 2]]
                    ],
                    ['call-void', "rt_lib_evict_handshakes"],
                    [
                        'let',
                        [[waited, i64, 0], [ts, i64, ['ptr->i64', [alloca, 16]]]],
                        [store, i64, ['i64->ptr', ts], 0, 0],
                        [store, i64, ['i64->ptr', ts], 8, 1000000],
                        [
                            while,
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                            [
                                'if',
                                ['>=', waited, 5000],
                                [progn, ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0], [ret, -1]]
                            ],
                            [
                                'if',
                                ['==', ['and', waited, 63], 0],
                                [progn, ['call-void', "rt_lib_wake_actors"], ['call-void', "rt_lib_evict_handshakes"]]
                            ],
                            ['sys-void', nanosleep, ts, 0],
                            ['set!', waited, ['+', waited, 1]]
                        ]
                    ],
                    ['call-void', "rt_lib_reap_all"],
                    [
                        'let',
                        [[lfd2, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0]]],
                        [
                            'if',
                            ['>=', lfd2, 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_listen_fd"]], 0, -1],
                                ['sys-void', close, lfd2]
                            ]
                        ]
                    ],
                    ['call-void', "rt_lib_stop_pool"],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0, 0],
                    [ret, 0]
                ],
                [portable, [ret, 0]]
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
                            ['==', st, 0],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                                ['call-void', "rt_lib_lock_release"],
                                [ret, 0]
                            ]
                        ],
                        [
                            'if',
                            ['==', st, -1],
                            [
                                progn,
                                [
                                    'if',
                                    [
                                        'or',
                                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0], 0],
                                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_pool_inited"]], 0], 0]
                                    ],
                                    [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                                ],
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                                ['call-void', "rt_lib_lock_release"],
                                [ret, 0]
                            ]
                        ],
                        [
                            'if',
                            ['==', st, -3],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 4],
                                ['call-void', "rt_lib_lock_release"],
                                [
                                    'let',
                                    [[frc, i64, [call, "rt_lib_stop_threads"]]],
                                    ['call-void', "rt_lib_lock_acquire"],
                                    [
                                        'if',
                                        ['!=', frc, 0],
                                        [
                                            progn,
                                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -3],
                                            ['call-void', "rt_lib_lock_release"],
                                            [ret, -1]
                                        ]
                                    ],
                                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                                    ['call-void', "rt_lib_release_globals"],
                                    ['call-void', "rt_lib_lock_release"],
                                    [ret, 0]
                                ]
                            ]
                        ],
                        ['if', ['!=', st, 1], [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]], 0], 0],
                            [progn, ['call-void', "rt_lib_lock_release"], [ret, -1]]
                        ],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 3],
                        ['call-void', "rt_lib_lock_release"]
                    ],
                    [
                        'let',
                        [[src, i64, [call, "rt_lib_stop_threads"]]],
                        ['call-void', "rt_lib_lock_acquire"],
                        [
                            'if',
                            ['or', ['!=', src, 0], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_count"]], 0], 0]],
                            [
                                progn,
                                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, 1],
                                ['call-void', "rt_lib_lock_release"],
                                [ret, -1]
                            ]
                        ]
                    ],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0, -2],
                    [
                        'let',
                        [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
                        ['call-ext-raw-void', "pthread_key_delete", 0, key]
                    ],
                    ['call-void', "rt_lib_release_globals"],
                    ['call-void', "rt_lib_lock_release"],
                    [ret, 0]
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

%% Return the Apple AArch64 machine-level pthread start routine rt_pal_pthread_trampoline (C ABI, x0 = start
%% packet) as AArch64 ASM IR: saves x19..x30, unpacks the packet through rt_pal_pthread_trampoline_prep, sets
%% x28 = tc, x27 = [tc+16] (hp), x26 = [tc+24] (hl), x19..x22 = nil and a hard-terminated counted frame
%% ([x29] = 0, [x29-8] = 0 slots), calls entry(arg), clears the --lib TLS binding, then publishes [tc+192] = 1
%% (store-release, last: a reaper or shutdown that sees it may free the TC and delete rt_lib_tc_key) and returns NULL.
%% Appended to Apple and Android objects only (never writes TPIDR_EL0, so Bionic's thread pointer stays intact).
xa_air_rt_pal_a64_pthread_tramp_ir() ->
    [
        [lbl, "rt_pal_pthread_trampoline"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['stp-pre', 19, 20, 31, -2],
        ['stp-pre', 21, 22, 31, -2],
        ['stp-pre', 23, 24, 31, -2],
        ['stp-pre', 25, 26, 31, -2],
        ['stp-pre', 27, 28, 31, -2],
        ['sub-i', 31, 31, 48],
        ['add-i', 1, 31, 0],
        [bl, "rt_pal_pthread_trampoline_prep"],
        ['ldr-x', 9, 31, 0],
        ['ldr-x', 0, 31, 8],
        ['ldr-x', 28, 31, 16],
        ['str-x', 28, 28, 0],
        ['ldr-x', 27, 28, 16],
        ['ldr-x', 26, 28, 24],
        [movz, 19, 7, 0],
        [movz, 20, 7, 0],
        [movz, 21, 7, 0],
        [movz, 22, 7, 0],
        ['add-i', 29, 31, 40],
        ['str-x', 31, 29, 0],
        ['stur-x', 31, 29, -8],
        [blr, 9],
        ['ldr-x', 0, 31, 24],
        [bl, "rt_pal_pthread_trampoline_fini"],
        ['ldr-x', 16, 31, 16],
        ['add-i', 16, 16, 192],
        [movz, 17, 1, 0],
        ['stlr-x', 17, 16],
        ['add-i', 31, 31, 48],
        ['ldp-post', 27, 28, 31, 2],
        ['ldp-post', 25, 26, 31, 2],
        ['ldp-post', 23, 24, 31, 2],
        ['ldp-post', 21, 22, 31, 2],
        ['ldp-post', 19, 20, 31, 2],
        ['ldp-post', 29, 30, 31, 2],
        [movz, 0, 0, 0],
        [ret]
    ].

%% Return the x86-64 Android (tc-r15) machine-level pthread start routine rt_pal_pthread_trampoline (SysV C ABI, rdi =
%% start packet) as x86-64 IR: saves rbx/rbp/r12..r15, unpacks the packet through rt_pal_pthread_trampoline_prep,
%% sets r15 = tc ([tc] = tc), r12 = [tc+16] (hp), r13 = [tc+24] (hl), rbx/r14 = nil and a terminated counted frame
%% ([rbp] = 0, [rbp-8] = 0 slots), calls entry(arg), clears the --lib TLS binding, then publishes [tc+192] = 1
%% (a plain x86-64 store is a release store; last, since a reaper or shutdown that sees it may free the TC and delete
%% rt_lib_tc_key), restores the callee-saved registers and returns NULL. Never touches %gs, FSGSBASE or arch_prctl (Bionic owns the thread's TLS).
xa_air_rt_pal_x64_pthread_tramp_ir() ->
    [
        [0, "rt_pal_pthread_trampoline"],
        [18, 3],
        [18, 5],
        [18, 12],
        [18, 13],
        [18, 14],
        [18, 15],
        [12, 4, 40],
        [1, 6, 4],
        [9, "rt_pal_pthread_trampoline_prep"],
        [2, 15, 4, 16],
        [3, 15, 0, 15],
        [2, 12, 15, 16],
        [2, 13, 15, 24],
        [4, 3, 7],
        [4, 14, 7],
        [2, 0, 4, 0],
        [2, 7, 4, 8],
        [20, 0],
        [1, 5, 4],
        [20, 0],
        [59, 0],
        [11, 4, 16],
        [2, 7, 4, 24],
        [9, "rt_pal_pthread_trampoline_fini"],
        [2, 10, 4, 16],
        [4, 11, 1],
        [3, 10, 192, 11],
        [11, 4, 40],
        [19, 15],
        [19, 14],
        [19, 13],
        [19, 12],
        [19, 5],
        [19, 3],
        [163, 0, 0],
        [21]
    ].

%% Drop the fail-closed AIR rt_pal_pthread_trampoline from a lowered runtime function list, for object writers
%% that append the machine-level trampoline (xa-air-rt-pal-a64-pthread-tramp-ir, xa-air-rt-pal-x64-pthread-tramp-ir)
%% under the same label.
xa_air_rt_pal_drop_fallback_tramp(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false -> case (xa_air_fn_name(al_car(Fns)) =:= "rt_pal_pthread_trampoline") of
            true -> xa_air_rt_pal_drop_fallback_tramp(al_cdr(Fns), Acc);
            false -> xa_air_rt_pal_drop_fallback_tramp(al_cdr(Fns), al_cons(al_car(Fns), Acc))
        end
    end.

%% Zero-copy FFI scan, span-eq & short-span memcpy routines (tier-1 sandbox=2 gated, bounds/wrap checked).
xa_air_rt_pal_ffi_scan_routines() ->
    [
        [
            routine,
            "rt_ffi_memcpy_raw",
            [[d, i64], [s, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['u>', n, 32],
                [progn, [memcpy, ['i64->ptr', d], ['i64->ptr', s], n], [ret, ['fix-word', [shl, n, 3]]]]
            ],
            ['if', ['<=', n, 0], [ret, ['fix-word', 0]]],
            [
                'let',
                [[dp, ptr, ['i64->ptr', d]], [sp, ptr, ['i64->ptr', s]]],
                [
                    'if',
                    ['u<=', n, 8],
                    [
                        progn,
                        ['if', ['==', n, 1], [progn, [store, i8, dp, 0, [load, i8, sp, 0]], [ret, ['fix-word', 8]]]],
                        ['if', ['==', n, 2], [progn, [store, i16, dp, 0, [load, i16, sp, 0]], [ret, ['fix-word', 16]]]],
                        [
                            'if',
                            ['==', n, 3],
                            [
                                'let',
                                [[h, i16, [load, i16, sp, 0]], [b, i8, [load, i8, sp, 2]]],
                                [store, i16, dp, 0, h],
                                [store, i8, dp, 2, b],
                                [ret, ['fix-word', 24]]
                            ]
                        ],
                        ['if', ['==', n, 4], [progn, [store, i32, dp, 0, [load, i32, sp, 0]], [ret, ['fix-word', 32]]]],
                        [
                            'let',
                            [[a0, i32, [load, i32, sp, 0]], [a1, i32, [load, i32, sp, ['-', n, 4]]]],
                            [store, i32, dp, 0, a0],
                            [store, i32, dp, ['-', n, 4], a1],
                            [ret, ['fix-word', [shl, n, 3]]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['u<=', n, 16],
                    [
                        'let',
                        [[b0, i64, [load, i64, sp, 0]], [b1, i64, [load, i64, sp, ['-', n, 8]]]],
                        [store, i64, dp, 0, b0],
                        [store, i64, dp, ['-', n, 8], b1],
                        [ret, ['fix-word', [shl, n, 3]]]
                    ]
                ],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'let',
                            [
                                [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, 0]],
                                [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 16]]]
                            ],
                            [vstore, [vec, i8, 16], dp, 0, v0],
                            [vstore, [vec, i8, 16], dp, ['-', n, 16], v1],
                            [ret, ['fix-word', [shl, n, 3]]]
                        ]
                    ],
                    [
                        aarch64,
                        [
                            'let',
                            [
                                [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, 0]],
                                [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 16]]]
                            ],
                            [vstore, [vec, i8, 16], dp, 0, v0],
                            [vstore, [vec, i8, 16], dp, ['-', n, 16], v1],
                            [ret, ['fix-word', [shl, n, 3]]]
                        ]
                    ],
                    [
                        portable,
                        [
                            'let',
                            [
                                [q0, i64, [load, i64, sp, 0]],
                                [q1, i64, [load, i64, sp, 8]],
                                [q2, i64, [load, i64, sp, ['-', n, 16]]],
                                [q3, i64, [load, i64, sp, ['-', n, 8]]]
                            ],
                            [store, i64, dp, 0, q0],
                            [store, i64, dp, 8, q1],
                            [store, i64, dp, ['-', n, 16], q2],
                            [store, i64, dp, ['-', n, 8], q3],
                            [ret, ['fix-word', [shl, n, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_find_json_special",
            [[pv, val], [sv, val], [ev, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [ws, i64, ['val->i64', sv]], [we, i64, ['val->i64', ev]]],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['or', ['or', wp, ws], we], 7], 0],
                        ['>', wp, 0],
                        ['>=', ws, 0],
                        ['>=', we, ws]
                    ],
                    [
                        'let',
                        [[p, i64, [shr, wp, 3]], [lo, i64, [shr, ws, 3]], [hi, i64, [shr, we, 3]]],
                        [
                            'if',
                            ['and', ['u<=', hi, 268435456], ['u>=', ['+', p, hi], p]],
                            [tailcall, "rt_w1d_json_special", p, lo, hi]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [lo, i64, [call, "rt_ffi_val_to_i64", sv]],
                    [hi, i64, [call, "rt_ffi_val_to_i64", ev]]
                ],
                [
                    'if',
                    ['==', p, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['or', ['<', lo, 0], ['<', hi, lo]], ['u>', hi, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                ['if', ['>', hi, 0], [call, "rt_ffi_ptr_add_raw", p, hi]],
                [tailcall, "rt_w1d_json_special", p, lo, hi]
            ]
        ],
        [
            routine,
            "rt_ffi_skip_json_ws",
            [[pv, val], [sv, val], [ev, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wp, i64, ['val->i64', pv]], [ws, i64, ['val->i64', sv]], [we, i64, ['val->i64', ev]]],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['or', ['or', wp, ws], we], 7], 0],
                        ['>', wp, 0],
                        ['>=', ws, 0],
                        ['>=', we, ws]
                    ],
                    [
                        'let',
                        [[p, i64, [shr, wp, 3]], [lo, i64, [shr, ws, 3]], [hi, i64, [shr, we, 3]]],
                        [
                            'if',
                            ['and', ['u<=', hi, 268435456], ['u>=', ['+', p, hi], p]],
                            [tailcall, "rt_w1d_skip_ws_rest", p, lo, hi]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [lo, i64, [call, "rt_ffi_val_to_i64", sv]],
                    [hi, i64, [call, "rt_ffi_val_to_i64", ev]]
                ],
                [
                    'if',
                    ['==', p, 0],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['or', ['<', lo, 0], ['<', hi, lo]], ['u>', hi, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                ['if', ['>', hi, 0], [call, "rt_ffi_ptr_add_raw", p, hi]],
                [tailcall, "rt_w1d_skip_ws_rest", p, lo, hi]
            ]
        ],
        [
            routine,
            "rt_ffi_span_eq",
            [[pv, val], [offv, val], [litv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [[wl, i64, ['val->i64', litv]]],
                ['if', ['!=', ['and', wl, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [wp, i64, ['val->i64', pv]],
                        [wo, i64, ['val->i64', offv]],
                        [lobj, i64, ['-', wl, 2]],
                        [n, i64, [load, i64, ['i64->ptr', lobj], 8]]
                    ],
                    [
                        'if',
                        ['and', ['==', ['and', ['or', wp, wo], 7], 0], ['>', wp, 0], ['>=', wo, 0], ['u<=', n, 268435456]],
                        [
                            'let*',
                            [[p, i64, [shr, wp, 3]], [off, i64, [shr, wo, 3]], [addr, i64, ['+', p, off]]],
                            [
                                'if',
                                ['and', ['u>=', addr, p], ['u>=', ['+', addr, n], addr]],
                                [tailcall, "rt_w1d_eq_bytes_val", addr, n, ['+', lobj, 16], n]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [off, i64, [call, "rt_ffi_val_to_i64", offv]]],
                        [
                            'if',
                            ['==', p, 0],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                        ],
                        [
                            'if',
                            ['or', ['<', off, 0], ['u>', n, 268435456]],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                        ],
                        [
                            'let',
                            [[addr, i64, [call, "rt_ffi_ptr_add_raw", p, off]]],
                            ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", addr, n]],
                            [tailcall, "rt_w1d_eq_bytes_val", addr, n, ['+', lobj, 16], n]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_copy_at",
            [[dpv, val], [dov, val], [spv, val], [sov, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
            [
                'let',
                [
                    [wdp, i64, ['val->i64', dpv]],
                    [wdo, i64, ['val->i64', dov]],
                    [wsp, i64, ['val->i64', spv]],
                    [wso, i64, ['val->i64', sov]],
                    [wn, i64, ['val->i64', nv]]
                ],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['or', ['or', ['or', wdp, wdo], ['or', wsp, wso]], wn], 7], 0],
                        ['>', wdp, 0],
                        ['>', wsp, 0],
                        ['>=', wn, 0]
                    ],
                    [
                        'let*',
                        [
                            [dp, i64, [shr, wdp, 3]],
                            [doff, i64, [sar, wdo, 3]],
                            [sp, i64, [shr, wsp, 3]],
                            [soff, i64, [sar, wso, 3]],
                            [n, i64, [shr, wn, 3]],
                            [d, i64, ['+', dp, doff]],
                            [s, i64, ['+', sp, soff]]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['u<=', n, 268435456],
                                ['>', d, 0],
                                ['>', s, 0],
                                ['if', ['>=', doff, 0], ['u>=', d, dp], ['u<', d, dp]],
                                ['if', ['>=', soff, 0], ['u>=', s, sp], ['u<', s, sp]],
                                ['u>=', ['+', d, n], d],
                                ['u>=', ['+', s, n], s]
                            ],
                            [tailcall, "rt_ffi_memcpy_raw", d, s, n]
                        ]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [dp, i64, [call, "rt_ffi_val_to_u64", dpv]],
                    [doff, i64, [call, "rt_ffi_val_to_i64", dov]],
                    [sp, i64, [call, "rt_ffi_val_to_u64", spv]],
                    [soff, i64, [call, "rt_ffi_val_to_i64", sov]],
                    [n, i64, [call, "rt_ffi_val_to_i64", nv]]
                ],
                [
                    'if',
                    ['or', ['==', dp, 0], ['==', sp, 0]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['<', n, 0], ['u>', n, 268435456]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[d, i64, [call, "rt_ffi_ptr_add_raw", dp, doff]], [s, i64, [call, "rt_ffi_ptr_add_raw", sp, soff]]],
                    [
                        'if',
                        ['or', ['==', d, 0], ['==', s, 0]],
                        [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                    ],
                    ['if', ['>', n, 0], [progn, [call, "rt_ffi_ptr_add_raw", d, n], [call, "rt_ffi_ptr_add_raw", s, n]]],
                    [tailcall, "rt_ffi_memcpy_raw", d, s, n]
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
            xa_air_rt_pal_ffi_scan_routines(),
            xa_air_rt_pal_lib_routines()
        ]
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

