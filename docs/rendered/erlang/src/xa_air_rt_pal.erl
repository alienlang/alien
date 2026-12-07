% [Alien pure view (erlang) | 40 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_pal_open_flag_bit/1, xa_air_rt_pal_zeros/2, xa_air_rt_pal_concat_rev/2, xa_air_rt_pal_concat/1, xa_air_rt_pal_data/0, xa_air_rt_pal_ext_names_loop/2, xa_air_rt_pal_str_in_p/2, xa_air_rt_pal_import_names/0, xa_air_rt_pal_core_routines/0, xa_air_rt_pal_fs_routines/0, xa_air_rt_pal_sync_net_routines/0, xa_air_rt_pal_compat_routines/0, xa_air_rt_pal_a64_pthread_tramp_ir/0, xa_air_rt_pal_x64_pthread_tramp_ir/0, xa_air_rt_pal_drop_fallback_tramp/2, xa_air_rt_pal_routines/0]).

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

%% Extract k little-endian bytes from an unsigned 64-bit integer for static table emission.
% local
xa_air_rt_pal_u64_bytes(V, K, Acc) ->
    case (K =< 0) of
        true -> lists:reverse(Acc);
        false ->
            Q = al_div(V, 256),
            xa_air_rt_pal_u64_bytes(Q, (K - 1), al_cons((V - (Q * 256)), Acc))
    end.

%% Flatten a list of 64-bit unsigned words into contiguous little-endian raw bytes.
% local
xa_air_rt_pal_u64s_bytes(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Bs = xa_air_rt_pal_u64_bytes(al_car(Xs), 8, nil),
            xa_air_rt_pal_u64s_bytes(al_cdr(Xs), xa_rev_prepend(Bs, Acc))
    end.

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
        [data, "rt_d_ffi_state_thread", "string", "FFI: ffi-state-get/set requires main thread\n"],
        [data, "rt_d_ffi_bmi2_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]],
        [
            data,
            "rt_d_pow10_16",
            "raw",
            xa_air_rt_pal_u64s_bytes(
                [
                    4607182418800017408,
                    4621819117588971520,
                    4636737291354636288,
                    4652007308841189376,
                    4666723172467343360,
                    4681608360884174848,
                    4696837146684686336,
                    4711630319722168320,
                    4726483295884279808,
                    4741671816366391296,
                    4756540486875873280,
                    4771362005757984768,
                    4786511204640096256,
                    4801453603149578240,
                    4816244402031689728,
                    4831355200913801216
                ],
                nil
            )
        ],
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

%% Probe FSGSBASE and translate PAL open flags to native flag bits.
% local
xa_air_rt_pal_core_open_flags() ->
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
        ]
    ].

%% Normalize host errno values for guarded and raw callers.
% local
xa_air_rt_pal_core_errno() ->
    [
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
        ]
    ].

%% Provide PAL mappings, page advice, protection, and JIT memory primitives.
% local
xa_air_rt_pal_core_memory() ->
    [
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
            "rt_pal_mlock",
            [[addr, i64], [sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [impl, [apple, [ret, -38]], [windows, [ret, -38]], [portable, [ret, [sys, mlock, addr, sz]]]]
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

%% Return PAL flag translation, 4-class error normalization, and memory management routines.
xa_air_rt_pal_core_routines() ->
    _Th1 = xa_air_rt_pal_core_memory(),
    _Th2 = xa_append_fast(xa_air_rt_pal_core_errno(), _Th1),
    xa_append_fast(xa_air_rt_pal_core_open_flags(), _Th2).

%% Provide fd I/O and normalize path and fd stat results.
% local
xa_air_rt_pal_fs_file_io() ->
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
        ]
    ].

%% Wrap path operations and descriptor flag changes in the PAL ABI.
% local
xa_air_rt_pal_fs_paths_and_flags() ->
    [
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
        ]
    ].

%% Provide clocks, RNG, exit, pipes, and executable path lookup.
% local
xa_air_rt_pal_fs_process_basics() ->
    [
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
        ]
    ].

%% Enumerate directory entries through the native filesystem ABI.
% local
xa_air_rt_pal_fs_directory_list() ->
    [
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
        ]
    ].

%% Provide process spawning and PATH-based executable lookup.
% local
xa_air_rt_pal_fs_spawn() ->
    [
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

%% Return PAL file, filesystem, time, RNG, and process routines.
xa_air_rt_pal_fs_routines() ->
    _Th1 = xa_air_rt_pal_fs_spawn(),
    _Th2 = xa_append_fast(xa_air_rt_pal_fs_directory_list(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_fs_process_basics(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_fs_paths_and_flags(), _Th3),
    xa_append_fast(xa_air_rt_pal_fs_file_io(), _Th4).

%% Provide basic thread creation, handle lookup, and joins.
% local
xa_air_rt_pal_sync_net_threads() ->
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
        ]
    ].

%% Provide pthread trampoline setup, teardown, and the fail-closed fallback.
% local
xa_air_rt_pal_sync_net_trampoline() ->
    [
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
        ]
    ].

%% Start runtime threads with a thread context and optional join handle.
% local
xa_air_rt_pal_sync_net_spawn_tc() ->
    [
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
        ]
    ].

%% Expose thread identity, stack bounds, and scheduler yield.
% local
xa_air_rt_pal_sync_net_stack_and_yield() ->
    [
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
        ]
    ].

%% Provide futex setup, teardown, wait, and wake across native ABIs.
% local
xa_air_rt_pal_sync_net_futex() ->
    [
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
        ]
    ].

%% Translate socket address buffers between the PAL and Darwin layouts.
% local
xa_air_rt_pal_sync_net_sockaddr() ->
    [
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
        ]
    ].

%% Provide socket creation and connection setup on each native ABI.
% local
xa_air_rt_pal_sync_net_connections() ->
    [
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
        ]
    ].

%% Provide socket message I/O and map Darwin socket option numbers.
% local
xa_air_rt_pal_sync_net_messages() ->
    [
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
        ]
    ].

%% Provide socket option access, name queries, shutdown, and polling.
% local
xa_air_rt_pal_sync_net_options_and_poll() ->
    [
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

%% Return PAL threading, stack bounds, Darwin 64-bucket futex parking table, and socket routines.
xa_air_rt_pal_sync_net_routines() ->
    _Th1 = xa_air_rt_pal_sync_net_options_and_poll(),
    _Th2 = xa_append_fast(xa_air_rt_pal_sync_net_messages(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_sync_net_connections(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_sync_net_sockaddr(), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_pal_sync_net_futex(), _Th4),
    _Th6 = xa_append_fast(xa_air_rt_pal_sync_net_stack_and_yield(), _Th5),
    _Th7 = xa_append_fast(xa_air_rt_pal_sync_net_spawn_tc(), _Th6),
    _Th8 = xa_append_fast(xa_air_rt_pal_sync_net_trampoline(), _Th7),
    xa_append_fast(xa_air_rt_pal_sync_net_threads(), _Th8).

%% Bridge Linux memory, open, RNG, clock, and futex calls to native APIs.
% local
xa_air_rt_pal_compat_memory_and_time() ->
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
        ]
    ].

%% Bridge legacy fd, polling, and path operations to native APIs.
% local
xa_air_rt_pal_compat_fd_and_paths() ->
    [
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
        ]
    ].

%% Bridge wait, signal delivery, and descriptor calls; supply ENOSYS stubs.
% local
xa_air_rt_pal_compat_process() ->
    [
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
            "rt_pal_sys_enosys6",
            [[a0, i64], [a1, i64], [a2, i64], [a3, i64], [a4, i64], [a5, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, -38]
        ]
    ].

%% Translate resource IDs, signals, masks, and sigaction layouts.
% local
xa_air_rt_pal_compat_signal_layout() ->
    [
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
        ]
    ].

%% Bridge resource limit queries and Linux stat layouts to native APIs.
% local
xa_air_rt_pal_compat_limits_and_stat() ->
    [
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

%% Return Apple syscall compatibility bridges used when legacy Linux (sys ...) forms lower on Darwin/iOS.
xa_air_rt_pal_compat_routines() ->
    _Th1 = xa_air_rt_pal_compat_limits_and_stat(),
    _Th2 = xa_append_fast(xa_air_rt_pal_compat_signal_layout(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_compat_process(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_compat_fd_and_paths(), _Th3),
    xa_append_fast(xa_air_rt_pal_compat_memory_and_time(), _Th4).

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

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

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

