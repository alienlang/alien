% [Alien pure view (erlang) | 52 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_pal_open_flag_bit/1, xa_air_rt_pal_zeros/2, xa_air_rt_pal_concat_rev/2, xa_air_rt_pal_concat/1, xa_air_rt_pal_u64_bytes/3, xa_air_rt_pal_u64s_bytes/2, xa_air_rt_pal_data/0, xa_air_rt_pal_ext_names_loop/2, xa_air_rt_pal_import_names/0, xa_air_rt_pal_core_routines/0, xa_air_rt_pal_sync_net_routines/0, xa_air_rt_pal_compat_routines/0, xa_air_rt_pal_a64_pthread_tramp_ir/0, xa_air_rt_pal_x64_pthread_tramp_ir/0, xa_air_rt_pal_drop_fallback_tramp/2, xa_air_rt_pal_sys_routines/0, xa_air_rt_pal_routines/0, xa_air_rt_pal_routines_lazy/0]).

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
xa_air_rt_pal_u64_bytes(V, K, Acc) ->
    case (K =< 0) of
        true -> lists:reverse(Acc);
        false ->
            Q = al_div(V, 256),
            xa_air_rt_pal_u64_bytes(Q, (K - 1), al_cons((V - (Q * 256)), Acc))
    end.

%% Flatten a list of 64-bit unsigned words into contiguous little-endian raw bytes.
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
        [data, "rt_mut_bytes_gen", "raw", 0],
        [data, "rt_lib_tc_key", "raw", 0],
        [data, "rt_lib_thr_live", "raw", 0],
        [data, "rt_lib_stopping", "raw", 0],
        [data, "rt_pool_stop", "raw", 0],
        [data, "rt_lib_orphan_msgs", "raw", 0],
        [data, "rt_has_fsgsbase", "raw", 0],
        [data, "rt_lib_pool_thr", "bytes", xa_air_rt_pal_zeros(128, nil)],
        [data, "rt_lib_init_errbuf", "bytes", xa_air_rt_pal_zeros(256, nil)],
        [data, "rt_pal_futex_table", "bytes", xa_air_rt_pal_zeros(8192, nil)],
        [data, "rt_d_ffi_slab_state", "raw", xa_air_rt_pal_zeros(120, nil)],
        [data, "rt_d_sym_t", "string", "t"],
        [data, "rt_d_pal_no_avx2", "string", "ALIEN_NO_AVX2"],
        [data, "rt_d_pal_no_fma3", "string", "ALIEN_FORCE_NO_FMA3"],
        [data, "rt_d_pal_no_sse42", "string", "ALIEN_NO_SSE42"],
        [data, "rt_d_pal_no_sse41", "string", "ALIEN_NO_SSE41"],
        [data, "rt_d_pal_no_avx512", "string", "ALIEN_NO_AVX512"],
        [data, "rt_d_pal_no_sha_ni", "string", "ALIEN_NO_SHA_NI"],
        [data, "rt_d_ffi_generic_err", "string", "Alien runtime error"],
        [data, "rt_d_ffi_null_ptr", "string", "FFI: null pointer\n"],
        [data, "rt_d_ffi_int_ovf", "string", "FFI: integer out of range\n"],
        [data, "rt_d_ffi_cstr_nul", "string", "FFI: string contains interior NUL byte\n"],
        [data, "rt_d_ffi_cstr_term", "string", "FFI: unterminated C string\n"],
        [data, "rt_d_ffi_oob", "string", "FFI: length or capacity out of bounds\n"],
        [data, "rt_d_ffi_not_u8v_or_str", "string", "FFI: expected u8-vec or str\n"],
        [data, "rt_d_ffi_ptr_ovf", "string", "FFI: pointer arithmetic overflow\n"],
        [data, "rt_d_ffi_state_thread", "string", "FFI: ffi-state-get/set requires main thread\n"],
        [
            data,
            "rt_d_ffi_handle_thread",
            "string",
            "FFI: ffi-handle-* is not supported on ACR green actors or par-pool workers\n"
        ],
        [data, "rt_d_mb_revoked", "string", "mut-bytes: slice revoked after export-c return\n"],
        [data, "rt_d_mb_wrong_thr", "string", "mut-bytes: wrong thread\n"],
        [data, "rt_d_mb_cap", "string", "c-mut-bytes: too many active borrowed slices (max 64)\n"],
        [data, "rt_d_mb_ro", "string", "c-bytes-view: read-only view cannot be mutated\n"],
        [data, "rt_d_ffi_bmi2_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]],
        [data, "rt_d_lib_pagesz", "raw", [0, 0, 0, 0, 0, 0, 0, 0]],
        [data, "rt_d_pal_main_stk_top", "raw", [0, 0, 0, 0, 0, 0, 0, 0]],
        [data, "rt_d_pal_auxv_cache", "raw", [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]],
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

%% Fast explicit-stack walk collecting deduplicated `call-ext*` C symbol names via direct pointer `eq` and a `!map`
%% seen set (zero `(str ...)`/`(sub ...)` allocations and zero O(N^2) list scans), preserving exact order.
% local
% !unique: Seen: !map
% -spec xa_air_rt_pal_ext_walk(any(), any(), map(), any()) -> any().
xa_air_rt_pal_ext_walk(Cur, Stk, Seen, Acc) ->
    case (not (is_list(Cur) andalso Cur =/= [])) of
        true -> case (Stk =:= nil orelse Stk =:= []) of
            true -> Acc;
            false -> xa_air_rt_pal_ext_walk(al_car(Stk), al_cdr(Stk), Seen, Acc)
        end;
        false -> case al_pairp(al_car(Cur)) of
            true -> F = al_car(Cur),
            H = al_car(F),
            ExtP = (al_pairp(al_cdr(F)) andalso
                ((H =:= 'call-ext-raw') orelse
                    (H =:= 'call-ext-raw-void') orelse
                    (H =:= 'call-ext') orelse
                    (H =:= 'call-ext-void') orelse
                    (H =:= 'call-ext-ty') orelse
                    (H =:= 'call-ext-raw-ty'))),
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
            Nstk = case al_pairp(al_cdr(Cur)) of
                true -> al_cons(al_cdr(Cur), Stk);
                false -> Stk
            end,
            case (is_list(Nm) andalso (not maps:is_key(Nm, Seen))) of
                true -> xa_air_rt_pal_ext_walk(al_cdr(F), Nstk, al_put(Seen, Nm, true), al_cons(Nm, Acc));
                false ->
                    xa_air_rt_pal_ext_walk(
                        case is_atom(H) of
                            true -> al_cdr(F);
                            false -> F
                        end,
                        Nstk,
                        Seen,
                        Acc
                    )
            end;
            false -> xa_air_rt_pal_ext_walk(al_cdr(Cur), Stk, Seen, Acc)
        end
    end.

%% Seed `!map` seen-set from any pre-existing entries in `acc` for `xa-air-rt-pal-ext-names-loop`.
% local
% !unique: M: !map, -> !map
% -spec xa_air_rt_pal_seed_seen(any(), map()) -> map().
xa_air_rt_pal_seed_seen(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xa_air_rt_pal_seed_seen(al_cdr(Xs), al_put(M, al_car(Xs), true))
    end.

%% Collect every C symbol named by a call-ext form inside one PAL form tree (explicit worklist, zero recursion).
%% Untyped forms carry the symbol at index 1, the `-ty` variants at index 2 after the return type.
xa_air_rt_pal_ext_names_loop(Stk, Acc) ->
    xa_air_rt_pal_ext_walk(Stk, nil, xa_air_rt_pal_seed_seen(Acc, #{}), Acc).

%% Return the deduplicated libc/libSystem symbols the runtime itself imports (every PAL call-ext target): the
%% complete set of legitimate non-user external references of a relocatable object, also reserved from export-c.
%% Pure foreign-memory FFI/scan routines contain no `call-ext` forms and are omitted here to avoid redundant expansion.
%% Raw compact PAL forms are scanned directly here because no `$x*` shorthand introduces `call-ext`/`call-ext-raw`.
xa_air_rt_pal_import_names() ->
    xa_air_rt_pal_ext_names_loop(
        xa_air_rt_pal_concat(
            [
                xa_air_rt_pal_vdso_resolver(),
                xa_air_rt_pal_vdso_clock(),
                xa_air_rt_pal_core_raw(),
                xa_air_rt_pal_fs_raw(),
                xa_air_rt_pal_sync_net_raw(),
                xa_air_rt_pal_compat_raw(),
                xa_air_rt_pal_mut_bytes_core(),
                xa_air_rt_pal_mut_bytes_write(),
                xa_air_rt_pal_darwin_reuse_routines(),
                xa_air_rt_pal_lib_trim_routines(),
                xa_air_rt_pal_lib_exit_trim_routines(),
                xa_air_rt_pal_lib_fast_routines(),
                xa_air_rt_pal_lib_raw()
            ]
        ),
        nil
    ).

%% Probe FSGSBASE and translate PAL open flags to native flag bits.
% local
xa_air_rt_pal_core_open_flags() ->
    Binds = [
        [p_no_avx, i64, ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, "rt_d_pal_no_avx2"]], 14]]],
        [p_no_fma, i64, ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, "rt_d_pal_no_fma3"]], 14]]],
        [p_no_sse, i64, ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, "rt_d_pal_no_sse42"]], 14]]],
        [
            no_avx,
            i64,
            [
                'if',
                [
                    'and',
                    ['!=', p_no_avx, 0],
                    ['==', [zext, i64, [load, i8, ['i64->ptr', p_no_avx], 0]], 49],
                    ['==', [zext, i64, [load, i8, ['i64->ptr', p_no_avx], 1]], 0]
                ],
                1,
                0
            ]
        ],
        [
            no_fma,
            i64,
            [
                'if',
                [
                    'and',
                    ['!=', p_no_fma, 0],
                    ['==', [zext, i64, [load, i8, ['i64->ptr', p_no_fma], 0]], 49],
                    ['==', [zext, i64, [load, i8, ['i64->ptr', p_no_fma], 1]], 0]
                ],
                1,
                0
            ]
        ],
        [
            no_sse,
            i64,
            [
                'if',
                [
                    'and',
                    ['!=', p_no_sse, 0],
                    ['==', [zext, i64, [load, i8, ['i64->ptr', p_no_sse], 0]], 49],
                    ['==', [zext, i64, [load, i8, ['i64->ptr', p_no_sse], 1]], 0]
                ],
                1,
                0
            ]
        ]
    ],
    Body = [
        [
            'if',
            ['!=', no_sse, 0],
            [store, i64, ['i64->ptr', ['sym-addr', "rt_has_sse42"]], 0, 2],
            ['if', ['!=', no_avx, 0], [store, i64, ['i64->ptr', ['sym-addr', "rt_has_sse42"]], 0, 8]]
        ],
        [
            'if',
            ['and', ['==', no_avx, 0], ['==', no_fma, 0]],
            [
                progn,
                ['call-void', "rt_x64_detect_avx2_fma"],
                [
                    'let',
                    [
                        [
                            p_no_512,
                            i64,
                            ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, "rt_d_pal_no_avx512"]], 14]]
                        ]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['==', p_no_512, 0],
                            ['!=', [zext, i64, [load, i8, ['i64->ptr', p_no_512], 0]], 49],
                            ['!=', [zext, i64, [load, i8, ['i64->ptr', p_no_512], 1]], 0]
                        ],
                        ['call-void', "rt_x64_detect_avx512vl_dq"]
                    ]
                ]
            ]
        ],
        [
            'let',
            [[p_no_s41, i64, ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, "rt_d_pal_no_sse41"]], 14]]]],
            [
                'if',
                [
                    'or',
                    ['==', p_no_s41, 0],
                    ['!=', [zext, i64, [load, i8, ['i64->ptr', p_no_s41], 0]], 49],
                    ['!=', [zext, i64, [load, i8, ['i64->ptr', p_no_s41], 1]], 0]
                ],
                ['call-void', "rt_x64_detect_sse41"]
            ]
        ],
        [store, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0, 0],
        [
            'let',
            [
                [
                    p_no_sha,
                    i64,
                    ['call-ext-raw', "getenv", 0, ['+', ['val->i64', [data, "rt_d_pal_no_sha_ni"]], 14]]
                ]
            ],
            [
                'if',
                [
                    'or',
                    ['==', p_no_sha, 0],
                    ['!=', [zext, i64, [load, i8, ['i64->ptr', p_no_sha], 0]], 49],
                    ['!=', [zext, i64, [load, i8, ['i64->ptr', p_no_sha], 1]], 0]
                ],
                ['call-void', "rt_x64_detect_sha_ni"]
            ]
        ],
        [ret]
    ],
    LinuxArm = ['let*' | [al_cons([hw2, i64, ['call-ext-raw', "getauxval", 0, 26]], Binds) | al_cons([
    'store-rel',
    i64,
    ['i64->ptr', ['sym-addr', "rt_has_fsgsbase"]],
    0,
    ['if', ['!=', ['and', hw2, 2], 0], 1, 0]
], Body)]],
    AndroidArm = ['let*' | al_cons(Binds, Body)],
    xa_air_rt_pal_ffi_sub(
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
                    ['x86-64-linux', '__linux__'],
                    ['x86-64-linux-android', '__android__'],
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
                            ['if', ['!=', ['and', pal_flags, 512], 0], ['set!', out, ['or', out, 2048]]],
                            ['if', ['!=', ['and', pal_flags, 1024], 0], ['set!', out, ['or', out, 131072]]]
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
                            ['if', ['!=', ['and', pal_flags, 512], 0], ['set!', out, ['or', out, 128]]],
                            ['if', ['!=', ['and', pal_flags, 1024], 0], ['set!', out, ['or', out, 256]]]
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
                            ['if', ['!=', ['and', pal_flags, 512], 0], ['set!', out, ['or', out, 128]]],
                            ['if', ['!=', ['and', pal_flags, 1024], 0], ['set!', out, ['or', out, 256]]]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ],
        [al_cons('__linux__', LinuxArm), al_cons('__android__', AndroidArm)]
    ).

%% Normalize host errno values for guarded and raw callers.
% local
xa_air_rt_pal_core_errno() ->
    al_cons([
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
], xa_air_rt_sub_rows(
    [
        routine,
        '__nm__',
        nil,
        '->',
        [i64],
        '__attrs__',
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
    ['__nm__', '__attrs__'],
    [
        [routine, "rt_pal_neg_errno", [attrs, noguard]],
        [routine, "rt_pal_neg_errno_raw", [attrs, noguard, 'no-tc']]
    ],
    nil
)).

%% Provide PAL mappings, page advice, protection, and JIT memory primitives.
% local
xa_air_rt_pal_core_memory() ->
    [
        [
            routine,
            "rt_pal_mmap_anon",
            [[sz, i64]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [m, ['call-ext-raw', "mmap", 0, 0, sz, 3, 4098, -1, 0]],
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
                        '$x9',
                        [m, ['call-ext-raw', "mmap", 0, 0, sz, 3, 4098, -1, 0]],
                        ['$x16', ['==', m, -1], "rt_pal_neg_errno_raw"],
                        [ret, m]
                    ]
                ],
                [portable, ['let', [[m, i64, [sys, mmap, 0, sz, 3, 34, -1, 0]]], [ret, m]]]
            ]
        ],
        [
            routine,
            "rt_pal_munmap",
            [['$x7', addr, sz]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "munmap", 0, addr, sz]]]],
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
            [['$x7', addr, sz]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "munmap", 0, addr, sz]]]],
                        ['$x16', ['<', rc, 0], "rt_pal_neg_errno_raw"],
                        [ret, 0]
                    ]
                ],
                [portable, [ret, [sys, munmap, addr, sz]]]
            ]
        ],
        [
            routine,
            "rt_pal_mprotect",
            [['$x7', addr, sz, prot]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "mprotect", 0, addr, sz, prot]]]],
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
            [['$x7', addr, sz, advice]],
            i64,
            [impl, [apple, [ret, 0]], [windows, [ret, 0]], [portable, [ret, [sys, madvise, addr, sz, advice]]]]
        ],
        [
            routine,
            "rt_pal_mlock",
            [['$x7', addr, sz]],
            i64,
            [impl, [apple, [ret, -38]], [windows, [ret, -38]], [portable, [ret, [sys, mlock, addr, sz]]]]
        ],
        [
            routine,
            "rt_pal_mmap_file_ro",
            [['$x7', fd, sz]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [m, ['call-ext-raw', "mmap", 0, 0, sz, 1, 2, fd, 0]],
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
                        '$x9',
                        [prot_on, ['$x12', write_p, 0, 1]],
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
            i64,
            [
                impl,
                [
                    darwin,
                    [
                        '$x9',
                        [m, ['call-ext-raw', "mmap", 0, 0, sz, 7, 6146, -1, 0]],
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
                        '$x9',
                        [prot_on, ['$x12', write_p, 0, 1]],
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
            [['$x7', addr, sz]],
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
%% Raw compact PAL core memory, errno, and open-flag routines.
% local
xa_air_rt_pal_core_raw() ->
    _Th1 = xa_air_rt_pal_core_memory(),
    _Th2 = xa_append_fast(xa_air_rt_pal_core_errno(), _Th1),
    xa_append_fast(xa_air_rt_pal_core_open_flags(), _Th2).

xa_air_rt_pal_core_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_pal_core_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Provide basic thread creation, handle lookup, and joins.
% local
xa_air_rt_pal_sync_net_threads() ->
    [
        [
            routine,
            "rt_pal_thread_spawn",
            [['$x7', fn_ptr, arg, out_tid]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_create", 0, out_tid, 0, fn_ptr, arg]]]],
                        ['$x14', ['!=', rc, 0], ['-', 0, [call, "rt_pal_map_os_errno", rc]]],
                        [ret, 0]
                    ]
                ],
                [
                    portable,
                    [
                        '$x9',
                        [rc, [call, "rt_clone_thread", fn_ptr, arg, out_tid, 0]],
                        ['if', ['<', rc, 0], [ret, rc]],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_spawn_thread",
            [['$x7', entry, arg, sbase, ssz, tc, counted]],
            i64,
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
                            ['$x2', attr_i, ['ptr->i64', [alloca, 128]], hout_i, ['ptr->i64', [alloca, 16]]]
                        ],
                        ['$x3', dp, 0, entry, 8, arg, 16, tc, 24, ['tc-load', 'ffi-host-gs']],
                        [store, i64, ['i64->ptr', hout_i], 0, 0],
                        [
                            '$x9',
                            [arc, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_attr_init", 0, attr_i]]]],
                            ['$x12', arc, [ret, ['-', 0, [call, "rt_pal_map_os_errno", arc]]]]
                        ],
                        [
                            '$x9',
                            [
                                src,
                                [
                                    sext,
                                    i64,
                                    [
                                        trunc,
                                        i32,
                                        ['call-ext-raw', "pthread_attr_setstack", 0, attr_i, ['+', sbase, 4096], ['-', ssz, 4160]]
                                    ]
                                ]
                            ],
                            [
                                '$x11',
                                ['!=', src, 0],
                                ['call-ext-raw-void', "pthread_attr_destroy", 0, attr_i],
                                [ret, ['-', 0, [call, "rt_pal_map_os_errno", src]]]
                            ]
                        ],
                        ['$x12', counted, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, 1]],
                        [
                            '$x9',
                            [
                                crc,
                                [
                                    sext,
                                    i64,
                                    [
                                        trunc,
                                        i32,
                                        ['call-ext-raw', "pthread_create", 0, hout_i, attr_i, ['sym-addr', "rt_thr_pthread_start"], desc]
                                    ]
                                ]
                            ],
                            ['call-ext-raw-void', "pthread_attr_destroy", 0, attr_i],
                            [
                                '$x12',
                                crc,
                                [
                                    progn,
                                    ['$x12', counted, [xadd, i64, ['i64->ptr', ['sym-addr', "rt_lib_thr_live"]], 0, -1]],
                                    [ret, ['-', 0, [call, "rt_pal_map_os_errno", crc]]]
                                ]
                            ],
                            [ret, ['$x6', hout_i, 0]]
                        ]
                    ]
                ],
                [
                    android,
                    [
                        '$x8',
                        [
                            hout_i,
                            ['ptr->i64', [alloca, 16]],
                            lib_p,
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', counted, 0],
                                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 0]
                                ],
                                1,
                                0
                            ],
                            rc,
                            0
                        ],
                        [store, i64, ['i64->ptr', hout_i], 0, 0],
                        ['set!', rc, [call, "rt_pal_thread_spawn_tc_opts", entry, arg, tc, hout_i, lib_p, lib_p]],
                        ['if', ['<', rc, 0], [ret, rc]],
                        [ret, ['$x6', hout_i, 0]]
                    ]
                ],
                [portable, [tailcall, "rt_clone_thread", entry, arg, ['+', sbase, ['-', ssz, 16]], tc]]
            ]
        ],
        [
            routine,
            "rt_pal_thread_handle",
            nil,
            i64,
            [
                impl,
                [static, [ret, [sys, gettid]]],
                [linux, [ret, ['call-ext-raw', "pthread_self", 0]]],
                [
                    apple,
                    [
                        '$x14',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 0],
                        ['or', ['call-ext-raw', "pthread_self", 0], [shl, 1, 63]]
                    ],
                    [ret, 0]
                ],
                [
                    android,
                    [
                        '$x14',
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_init_state"]], 0], 0],
                        ['or', ['call-ext-raw', "pthread_self", 0], [shl, 1, 63]]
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
            i64,
            [
                impl,
                [static, [ret, 0]],
                [
                    linux,
                    ['$x13', [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_tryjoin_np", 0, h, 0]]], [ret, 1]],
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
                        '$x11',
                        ['<', h, 0],
                        ['call-ext-raw-void', "pthread_join", 0, ['and', h, 9223372036854775807], 0],
                        [ret]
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
    PrepBody = [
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
    ],
    FiniBody = [
        'if',
        ['!=', tls_bound, 0],
        [
            'let',
            [[key, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_lib_tc_key"]], 0]]],
            ['call-ext-raw-void', "pthread_setspecific", 0, key, 0]
        ]
    ],
    xa_air_rt_pal_ffi_sub(
        [
            [
                routine,
                "rt_pal_pthread_trampoline_prep",
                [[pkt, i64], [out_buf, i64]],
                '->',
                nil,
                [attrs, noguard, 'no-tc'],
                [impl, [apple, '__prep__'], [android, '__prep__'], [portable, [ret]]]
            ],
            [
                routine,
                "rt_pal_pthread_trampoline_fini",
                [[tls_bound, i64]],
                '->',
                nil,
                [attrs, noguard, 'no-tc'],
                [impl, [apple, '__fini__', [ret]], [android, '__fini__', [ret]], [portable, [ret]]]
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
        ],
        [al_cons('__prep__', PrepBody), al_cons('__fini__', FiniBody)]
    ).

%% Start runtime threads with a thread context and optional join handle.
% local
xa_air_rt_pal_sync_net_spawn_tc() ->
    ArmT = [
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
                '__detach__',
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
    AppleArm = al_cons(apple, xa_air_rt_pal_ffi_sub(
    ArmT,
    [
        [
            '__detach__',
            'if',
            ['==', joinable, 0],
            ['call-ext-raw-void', "pthread_attr_setdetachstate", 0, attr_i, 2]
        ]
    ]
)),
    AndroidArm = al_cons(android, xa_air_rt_pal_ffi_sub(
    ArmT,
    [
        [
            '__detach__',
            'if',
            ['and', ['==', joinable, 0], ['!=', entry_fn, ['sym-addr', "rt_pool_worker_entry"]]],
            ['call-ext-raw-void', "pthread_attr_setdetachstate", 0, attr_i, 1]
        ]
    ]
)),
    xa_air_rt_pal_ffi_sub(
        [
            [
                routine,
                "rt_pal_thread_spawn_tc_opts",
                [[entry_fn, i64], [arg, i64], [tc, i64], [out_tid, i64], [joinable, i64], [counted, i64]],
                '->',
                [i64],
                [attrs, noguard],
                [impl, '__apple__', '__android__', [portable, [ret, -38]]]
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
        ],
        [al_cons('__apple__', AppleArm), al_cons('__android__', AndroidArm)]
    ).

%% Cache OS page size and initial main-stack VMA end from auxv once per process (never reset on shutdown).
% local
xa_air_rt_pal_sync_net_auxv() ->
    [[
        routine,
        "rt_pal_auxv_query",
        [['$x7', want_top, fp]],
        '->',
        [i64],
        [attrs, noguard, 'no-tc'],
        [
            impl,
            [static, [ret, 0]],
            [apple, [ret, 0]],
            [windows, [ret, 0]],
            [
                'x86-64-linux',
                ['$x13', want_top, [ret, 4096]],
                [
                    'let*',
                    [
                        [tp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_pal_main_stk_top"]]]],
                        [ctop, i64, ['load-acq', i64, tp, 0]]
                    ],
                    ['$x14', ['or', ['!=', ctop, 0], ['==', want_top, 2]], ctop],
                    [
                        '$x9',
                        [execfn, ['call-ext-raw', "getauxval", 0, 31]],
                        ['$x13', execfn, [progn, ['store-rel', i64, tp, 0, 1], [ret, 1]]],
                        [
                            'if',
                            ['and', ['u>', execfn, fp], ['u<', ['-', execfn, fp], 67108864]],
                            [
                                '$x9',
                                [p, execfn, n, 0],
                                [
                                    while,
                                    ['and', ['<', n, 4096], ['!=', [zext, i64, [load, i8, ['i64->ptr', p], 0]], 0]],
                                    ['set!', p, ['+', p, 1]],
                                    ['set!', n, ['+', n, 1]]
                                ],
                                [
                                    'if',
                                    ['<', n, 4096],
                                    [
                                        '$x9',
                                        ['end', ['+', p, 1]],
                                        [
                                            'if',
                                            ['u<=', 'end', -4096],
                                            [
                                                '$x9',
                                                [top, ['and', ['+', 'end', 4095], -4096]],
                                                ['$x11', ['u>', top, fp], ['store-rel', i64, tp, 0, top], [ret, top]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [ret, 0]
                    ]
                ]
            ],
            [
                portable,
                [
                    'let',
                    [[cp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_pal_auxv_cache"]]]]],
                    [
                        '$x13',
                        want_top,
                        ['$x9', [cpg, ['load-acq', i64, cp, 0]], ['$x12', cpg, [ret, cpg]]],
                        [
                            '$x9',
                            [ctop, ['load-acq', i64, cp, 8]],
                            ['$x14', ['or', ['!=', ctop, 0], ['==', want_top, 2]], ctop]
                        ]
                    ],
                    [
                        'let',
                        [
                            [pth, ptr, [alloca, 16]],
                            [buf, ptr, [alloca, 512]],
                            ['$x2', afd, -4, have, 0, pg, 4096, execfn, 0, done, 0]
                        ],
                        [store, i32, pth, 0, [trunc, i32, 1869770799]],
                        [store, i32, pth, 4, [trunc, i32, 1702047587]],
                        [store, i32, pth, 8, [trunc, i32, 1630496364]],
                        [store, i32, pth, 12, [trunc, i32, 7764085]],
                        [while, ['==', afd, -4], ['set!', afd, [sys, openat, -100, ['ptr->i64', pth], 524288, 0]]],
                        [
                            '$x11',
                            ['<', afd, 0],
                            [
                                '$x11',
                                ['and', ['!=', afd, -24], ['!=', afd, -23], ['!=', afd, -12]],
                                ['store-rel', i64, cp, 0, 4096],
                                ['$x12', want_top, ['store-rel', i64, cp, 8, 1]]
                            ],
                            [ret, ['$x13', want_top, 4096, 0]]
                        ],
                        [
                            while,
                            ['==', done, 0],
                            [
                                '$x9',
                                [nr, [sys, read, afd, ['+', ['ptr->i64', buf], have], ['-', 512, have]]],
                                ['if', ['==', nr, -4], [continue]],
                                ['if', ['<=', nr, 0], [break]],
                                ['$x23', have, nr],
                                [
                                    'let',
                                    [[off, i64, 0]],
                                    [
                                        while,
                                        ['<=', ['+', off, 16], have],
                                        [
                                            'let*',
                                            [
                                                [ep, ptr, ['i64->ptr', ['+', ['ptr->i64', buf], off]]],
                                                ['$x2', at, [load, i64, ep, 0], av, [load, i64, ep, 8]]
                                            ],
                                            ['$x15', ['==', at, 6], pg, av],
                                            ['$x15', ['==', at, 31], execfn, av],
                                            ['$x11', ['==', at, 0], ['set!', done, 1], [break]]
                                        ],
                                        ['set!', off, ['+', off, 16]]
                                    ],
                                    [
                                        '$x13',
                                        done,
                                        [
                                            '$x9',
                                            ['rem', ['-', have, off]],
                                            [
                                                'if',
                                                ['and', ['>', 'rem', 0], ['>', off, 0]],
                                                [memcpy, buf, ['i64->ptr', ['+', ['ptr->i64', buf], off]], 'rem']
                                            ],
                                            ['set!', have, 'rem']
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['sys-void', close, afd],
                        ['$x15', ['or', ['<', pg, 4096], ['>', pg, 65536], ['!=', ['and', pg, ['-', pg, 1]], 0]], pg, 4096],
                        ['store-rel', i64, cp, 0, pg],
                        ['$x13', want_top, [ret, pg]],
                        ['$x13', execfn, [progn, ['store-rel', i64, cp, 8, 1], [ret, 1]]],
                        [
                            'if',
                            ['and', ['u>', execfn, fp], ['u<', ['-', execfn, fp], 67108864]],
                            [
                                '$x9',
                                [p, execfn, n, 0],
                                [
                                    while,
                                    ['and', ['<', n, 4096], ['!=', [zext, i64, [load, i8, ['i64->ptr', p], 0]], 0]],
                                    ['set!', p, ['+', p, 1]],
                                    ['set!', n, ['+', n, 1]]
                                ],
                                [
                                    'if',
                                    ['<', n, 4096],
                                    [
                                        '$x8',
                                        ['end', ['+', p, 1], pm, ['-', pg, 1]],
                                        [
                                            'if',
                                            ['u<=', 'end', ['-', -1, pm]],
                                            [
                                                '$x9',
                                                [top, ['and', ['+', 'end', pm], ['xor', pm, -1]]],
                                                ['$x11', ['u>', top, fp], ['store-rel', i64, cp, 8, top], [ret, top]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [ret, 0]
                    ]
                ]
            ]
        ]
    ]].

%% Expose thread identity, stack bounds, and scheduler yield.
% local
xa_air_rt_pal_sync_net_stack_and_yield() ->
    [
        [
            routine,
            "rt_pal_tid",
            nil,
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            tid_i,
                            ['ptr->i64', [alloca, 8]],
                            '_rc',
                            [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_threadid_np", 0, 0, tid_i]]]
                        ],
                        [ret, ['$x6', tid_i, 0]]
                    ]
                ],
                [portable, [ret, [sys, gettid]]]
            ]
        ],
        [
            routine,
            "rt_pal_stack_limit",
            nil,
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            self,
                            ['call-ext-raw', "pthread_self", 0],
                            top,
                            ['call-ext-raw', "pthread_get_stackaddr_np", 0, self],
                            sz,
                            ['call-ext-raw', "pthread_get_stacksize_np", 0, self]
                        ],
                        ['$x14', ['and', ['u>', top, sz], ['u>=', sz, 131072]], ['+', ['-', top, sz], 65536]],
                        ['$x14', ['and', ['u>', top, sz], ['u>=', sz, 16384]], ['+', ['-', top, sz], [shr, sz, 1]]],
                        [ret, ['-', ['fp-get'], 524288]]
                    ]
                ],
                [
                    portable,
                    [
                        '$x9',
                        [lim, ['$x6', ['sym-addr', "rt_main_stk_limit"], 0]],
                        ['$x12', lim, [ret, lim]],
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
                        '$x9',
                        [lim, ['$x6', ['sym-addr', "rt_main_stk_limit"], 0]],
                        ['$x12', lim, [ret, lim]],
                        [ret, ['-', ['fp-get'], 524288]]
                    ]
                ],
                [
                    apple,
                    [
                        '$x8',
                        [
                            fp,
                            ['fp-get'],
                            self,
                            ['call-ext-raw', "pthread_self", 0],
                            top,
                            ['call-ext-raw', "pthread_get_stackaddr_np", 0, self],
                            sz,
                            ['call-ext-raw', "pthread_get_stacksize_np", 0, self]
                        ],
                        [
                            'if',
                            ['and', ['u>', top, sz], ['!=', sz, 0]],
                            [
                                '$x9',
                                [base, ['-', top, sz]],
                                [
                                    '$x11',
                                    ['and', ['u>', fp, base], ['u<', fp, top]],
                                    ['$x14', ['u>=', sz, 131072], ['+', base, 65536]],
                                    ['$x14', ['u>=', sz, 16384], ['+', base, [shr, sz, 1]]]
                                ]
                            ]
                        ],
                        [ret, -1]
                    ]
                ],
                [
                    portable,
                    [
                        '$x8',
                        [fp, ['fp-get'], ptop, [call, "rt_pal_auxv_query", 2, 0]],
                        [
                            'if',
                            [
                                'or',
                                ['==', ptop, 0],
                                ['and', ['u>', ptop, 1], ['u<', fp, ptop], ['u<', ['-', ptop, fp], 67108864]]
                            ],
                            [
                                'if',
                                ['==', [sys, gettid], [sys, getpid]],
                                [
                                    'let*',
                                    [[rlim, ptr, [alloca, 16]], [rrc, i64, [sys, prlimit64, 0, 3, 0, ['ptr->i64', rlim]]]],
                                    [
                                        '$x13',
                                        rrc,
                                        [
                                            '$x9',
                                            [slim, ['and', [load, i64, rlim, 0], -4096]],
                                            [
                                                'if',
                                                ['and', ['u>=', slim, 16384], ['u<=', slim, 67108864]],
                                                [
                                                    '$x9',
                                                    [top, ['if', ['u>', ptop, 1], ptop, [call, "rt_pal_auxv_query", 1, fp]]],
                                                    [
                                                        'if',
                                                        ['and', ['u>', top, 1], ['u>', top, slim]],
                                                        [
                                                            'let',
                                                            [[bot, i64, ['-', top, slim]]],
                                                            [
                                                                '$x14',
                                                                ['and', ['u<', fp, top], ['u>', fp, bot]],
                                                                ['+', bot, ['if', ['u>=', slim, 131072], 65536, [shr, slim, 1]]]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            '$x8',
                            [
                                attr_i,
                                ['ptr->i64', [alloca, 64]],
                                addr_i,
                                ['ptr->i64', [alloca, 8]],
                                sz_i,
                                ['ptr->i64', [alloca, 8]],
                                self,
                                ['call-ext-raw', "pthread_self", 0],
                                rc1,
                                [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_getattr_np", 0, self, attr_i]]]
                            ],
                            [
                                '$x13',
                                rc1,
                                [
                                    '$x9',
                                    [rc2, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_attr_getstack", 0, attr_i, addr_i, sz_i]]]],
                                    ['call-ext-raw-void', "pthread_attr_destroy", 0, attr_i],
                                    [
                                        '$x13',
                                        rc2,
                                        [
                                            '$x9',
                                            [base, ['$x6', addr_i, 0], sz, ['$x6', sz_i, 0]],
                                            [
                                                'if',
                                                ['and', ['!=', base, 0], ['u<=', base, ['-', -1, sz]]],
                                                [
                                                    '$x8',
                                                    ['end', ['+', base, sz], hi, ['if', ['u<=', 'end', -4097], ['+', 'end', 4096], -1]],
                                                    [
                                                        '$x11',
                                                        ['and', ['u>', fp, base], ['u<', fp, hi]],
                                                        ['$x14', ['u>=', sz, 131072], ['+', base, 65536]],
                                                        ['$x14', ['u>=', sz, 16384], ['+', base, [shr, sz, 1]]]
                                                    ]
                                                ]
                                            ],
                                            [ret, -1]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, ['-', fp, 524288]]
                        ]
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
                        '$x9',
                        [base, ['sym-addr', "rt_pal_futex_table"], i, 0],
                        [
                            while,
                            ['<', i, 64],
                            [
                                '$x8',
                                [
                                    b,
                                    ['+', base, [shl, i, 7]],
                                    rc1,
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_mutex_init", 0, b, 0]]]
                                ],
                                [
                                    '$x12',
                                    rc1,
                                    [
                                        progn,
                                        [
                                            '$x9',
                                            [j, ['-', i, 1]],
                                            [
                                                while,
                                                ['>=', j, 0],
                                                [
                                                    '$x9',
                                                    [bj, ['+', base, [shl, j, 7]]],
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
                                    '$x9',
                                    [rc2, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_cond_init", 0, ['+', b, 64], 0]]]],
                                    [
                                        '$x12',
                                        rc2,
                                        [
                                            progn,
                                            ['call-ext-raw-void', "pthread_mutex_destroy", 0, b],
                                            [
                                                '$x9',
                                                [j, ['-', i, 1]],
                                                [
                                                    while,
                                                    ['>=', j, 0],
                                                    [
                                                        '$x9',
                                                        [bj, ['+', base, [shl, j, 7]]],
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
                        '$x9',
                        [base, ['sym-addr', "rt_pal_futex_table"], i, 0],
                        [
                            while,
                            ['<', i, 64],
                            [
                                '$x9',
                                [b, ['+', base, [shl, i, 7]]],
                                [
                                    '$x12',
                                    ['$x6', ['+', b, 112], 0],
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
            [['$x7', addr, expected, timeout_ns]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            idx,
                            ['and', [shr, addr, 3], 63],
                            b,
                            ['+', ['sym-addr', "rt_pal_futex_table"], [shl, idx, 7]],
                            rc_lk,
                            [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_mutex_lock", 0, b]]]
                        ],
                        ['$x12', rc_lk, [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc_lk]]]],
                        [
                            '$x9',
                            [
                                cur,
                                [sext, i64, ['load-acq', i32, ['i64->ptr', addr], 0]],
                                exp32,
                                [sext, i64, [trunc, i32, expected]]
                            ],
                            ['$x11', ['!=', cur, exp32], ['call-ext-raw-void', "pthread_mutex_unlock", 0, b], [ret, -11]]
                        ],
                        ['$x11', ['<', timeout_ns, -1], ['call-ext-raw-void', "pthread_mutex_unlock", 0, b], [ret, -22]],
                        [
                            '$x9',
                            [rc_w, 0],
                            [
                                'if',
                                ['==', timeout_ns, -1],
                                ['set!', rc_w, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_cond_wait", 0, ['+', b, 64], b]]]],
                                [
                                    'let*',
                                    [[ts_i, i64, ['ptr->i64', [alloca, 16]]], [ts, ptr, ['i64->ptr', ts_i]]],
                                    ['$x3', ts, 0, [sdiv, timeout_ns, 1000000000], 8, [srem, timeout_ns, 1000000000]],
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
                            ['$x13', rc_w, [ret, 0]],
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
                            ['$x3', ts, 0, [sdiv, timeout_ns, 1000000000], 8, [srem, timeout_ns, 1000000000]],
                            [ret, [sys, futex, addr, 128, expected, ['ptr->i64', ts], 0, 0]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_futex_wake",
            [['$x7', addr, count]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            idx,
                            ['and', [shr, addr, 3], 63],
                            b,
                            ['+', ['sym-addr', "rt_pal_futex_table"], [shl, idx, 7]],
                            rc_lk,
                            [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_mutex_lock", 0, b]]]
                        ],
                        ['$x12', rc_lk, [ret, ['-', 0, [call, "rt_pal_map_os_errno", rc_lk]]]],
                        [
                            '$x9',
                            [rc_w, [sext, i64, [trunc, i32, ['call-ext-raw', "pthread_cond_broadcast", 0, ['+', b, 64]]]]],
                            ['call-ext-raw-void', "pthread_mutex_unlock", 0, b],
                            ['$x13', rc_w, [ret, 0]],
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
            [['$x7', src, slen, dst]],
            i64,
            ['$x14', ['or', ['==', src, 0], ['<', slen, 2], ['>', slen, 128]], src],
            [memcpy, ['i64->ptr', dst], ['i64->ptr', src], slen],
            [
                '$x9',
                [b0, ['$x5', ['i64->ptr', dst], 0], b1, ['$x5', ['i64->ptr', dst], 1]],
                [
                    '$x13',
                    b1,
                    [
                        'if',
                        ['or', ['==', b0, 1], ['==', b0, 2]],
                        [
                            progn,
                            ['$x4', ['i64->ptr', dst], 0, ['if', ['and', ['==', b0, 1], ['>', slen, 106]], 106, slen]],
                            ['$x4', ['i64->ptr', dst], 1, b0]
                        ],
                        ['$x11', ['==', b0, 10], ['$x4', ['i64->ptr', dst], 0, slen], ['$x4', ['i64->ptr', dst], 1, 30]]
                    ]
                ]
            ],
            [ret, dst]
        ],
        [
            routine,
            "rt_pal_sun_path_too_long",
            [['$x7', sa, slen]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            ['if', ['or', ['==', sa, 0], ['<', slen, 3]], [ret, 0]],
            ['if', ['!=', [zext, i64, [load, i16, ['i64->ptr', sa], 0]], 1], [ret, 0]],
            [
                '$x9',
                [n, 0, lim, ['-', slen, 2]],
                [
                    while,
                    ['<', n, lim],
                    ['$x13', ['$x5', ['i64->ptr', ['+', sa, 2]], n], [break]],
                    ['set!', n, ['+', n, 1]]
                ],
                [ret, ['if', ['>', n, 103], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_pal_sockaddr_len_darwin",
            [['$x7', sa, slen]],
            i64,
            ['if', ['or', ['==', sa, 0], ['<', slen, 2]], [ret, slen]],
            ['$x14', ['and', ['==', ['$x5', ['i64->ptr', sa], 1], 1], ['>', slen, 106]], 106],
            [ret, slen]
        ],
        [
            routine,
            "rt_pal_sockaddr_from_darwin",
            [['$x7', addr, addrlen_ptr]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['if', ['==', addr, 0], [ret]],
            ['if', ['and', ['!=', addrlen_ptr, 0], ['<', ['$x29', ['i64->ptr', addrlen_ptr], 0], 2]], [ret]],
            [
                '$x9',
                [fam, ['$x5', ['i64->ptr', addr], 1]],
                ['$x15', ['==', fam, 30], fam, 10],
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
            [['$x7', domain, stype, proto]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            ['$x2', ddom, ['if', ['==', domain, 10], 30, domain], base_ty, ['and', stype, 255]],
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
            [['$x7', fd, addr, addrlen]],
            i64,
            [
                impl,
                [
                    apple,
                    ['$x12', [call, "rt_pal_sun_path_too_long", addr, addrlen], [ret, -36]],
                    [
                        '$x8',
                        [
                            sa_i,
                            ['ptr->i64', [alloca, 128]],
                            p,
                            [call, "rt_pal_sockaddr_to_darwin", addr, addrlen, sa_i],
                            rc,
                            [
                                sext,
                                i64,
                                [trunc, i32, ['call-ext-raw', "bind", 0, fd, p, [call, "rt_pal_sockaddr_len_darwin", p, addrlen]]]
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
            [['$x7', fd, backlog]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "listen", 0, fd, backlog]]]],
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
            [['$x7', fd, addr, addrlen_ptr, flags]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [cfd, [sext, i64, [trunc, i32, ['call-ext-raw', "accept", 0, fd, addr, addrlen_ptr]]]],
                        ['if', ['<', cfd, 0], [tailcall, "rt_pal_neg_errno"]],
                        ['call-void', "rt_pal_sockaddr_from_darwin", addr, addrlen_ptr],
                        ['call-void', "rt_pal_fcntl_cloexec", cfd],
                        ['call-void', "rt_pal_fcntl_nonblock", cfd, ['$x12', ['and', flags, 2048], 1, 0]],
                        [ret, cfd]
                    ]
                ],
                [portable, [ret, [sys, accept4, fd, addr, addrlen_ptr, flags]]]
            ]
        ],
        [
            routine,
            "rt_pal_connect",
            [['$x7', fd, addr, addrlen]],
            i64,
            [
                impl,
                [
                    apple,
                    ['$x12', [call, "rt_pal_sun_path_too_long", addr, addrlen], [ret, -36]],
                    [
                        '$x8',
                        [
                            sa_i,
                            ['ptr->i64', [alloca, 128]],
                            p,
                            [call, "rt_pal_sockaddr_to_darwin", addr, addrlen, sa_i],
                            rc,
                            [
                                sext,
                                i64,
                                [
                                    trunc,
                                    i32,
                                    ['call-ext-raw', "connect", 0, fd, p, [call, "rt_pal_sockaddr_len_darwin", p, addrlen]]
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
            [['$x7', fd, buf, n, flags, addr, addrlen]],
            i64,
            [
                impl,
                [
                    apple,
                    ['$x12', [call, "rt_pal_sun_path_too_long", addr, addrlen], [ret, -36]],
                    [
                        '$x8',
                        [
                            sa_i,
                            ['ptr->i64', [alloca, 128]],
                            p,
                            ['if', ['!=', addr, 0], [call, "rt_pal_sockaddr_to_darwin", addr, addrlen, sa_i], 0],
                            dfl0,
                            ['and', flags, -16449],
                            dfl,
                            ['if', ['!=', ['and', flags, 64], 0], ['or', dfl0, 128], dfl0],
                            dlen,
                            ['if', ['!=', p, 0], [call, "rt_pal_sockaddr_len_darwin", p, addrlen], 0],
                            rc,
                            ['call-ext-raw', "sendto", 0, fd, buf, n, dfl, p, dlen]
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
            [['$x7', fd, mh, flags]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            dfl0,
                            ['and', flags, -16449],
                            dfl,
                            ['if', ['!=', ['and', flags, 64], 0], ['or', dfl0, 128], dfl0],
                            rc,
                            ['call-ext-raw', "sendmsg", 0, fd, mh, dfl]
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
            [['$x7', fd, buf, n, flags, addr, addrlen_ptr]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            dfl0,
                            ['and', flags, -65],
                            dfl,
                            ['if', ['!=', ['and', flags, 64], 0], ['or', dfl0, 128], dfl0],
                            rc,
                            ['call-ext-raw', "recvfrom", 0, fd, buf, n, dfl, addr, addrlen_ptr]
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
            ['$x14', ['==', optname, 13], 4224],
            ['$x14', ['==', optname, 15], 512],
            ['$x14', ['==', optname, 18], 4100],
            ['$x14', ['==', optname, 19], 4099],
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
            [['$x7', fd, level, optname, optval, optlen]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [
                            dlvl,
                            ['if', ['==', level, 1], 65535, level],
                            dopt,
                            ['if', ['==', level, 1], [call, "rt_pal_darwin_so_opt", optname], optname]
                        ],
                        ['if', ['<', dopt, 0], [ret, -92]],
                        ['$x15', ['and', ['==', level, 41], ['==', optname, 26]], dopt, 27],
                        [
                            '$x9',
                            [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "setsockopt", 0, fd, dlvl, dopt, optval, optlen]]]],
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
            [['$x7', fd, level, optname, optval, optlen_ptr]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [
                            dlvl,
                            ['if', ['==', level, 1], 65535, level],
                            dopt,
                            ['if', ['==', level, 1], [call, "rt_pal_darwin_so_opt", optname], optname]
                        ],
                        ['if', ['<', dopt, 0], [ret, -92]],
                        ['$x15', ['and', ['==', level, 41], ['==', optname, 26]], dopt, 27],
                        [
                            '$x9',
                            [
                                rc,
                                [sext, i64, [trunc, i32, ['call-ext-raw', "getsockopt", 0, fd, dlvl, dopt, optval, optlen_ptr]]]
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
            [['$x7', fd, addr, addrlen_ptr]],
            i64,
            [
                impl,
                [static, [ret, -38]],
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "getsockname", 0, fd, addr, addrlen_ptr]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        ['call-void', "rt_pal_sockaddr_from_darwin", addr, addrlen_ptr],
                        [ret, 0]
                    ]
                ],
                [
                    portable,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "getsockname", 0, fd, addr, addrlen_ptr]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_getpeername",
            [['$x7', fd, addr, addrlen_ptr]],
            i64,
            [
                impl,
                [static, [ret, -38]],
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "getpeername", 0, fd, addr, addrlen_ptr]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        ['call-void', "rt_pal_sockaddr_from_darwin", addr, addrlen_ptr],
                        [ret, 0]
                    ]
                ],
                [
                    portable,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "getpeername", 0, fd, addr, addrlen_ptr]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_shutdown",
            [['$x7', fd, how]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "shutdown", 0, fd, how]]]],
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
            [['$x7', fds, nfds, timeout_ms]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "poll", 0, fds, nfds, timeout_ms]]]],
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
                            ['$x3', ts, 0, [sdiv, timeout_ms, 1000], 8, ['*', [srem, timeout_ms, 1000], 1000000]],
                            [ret, [sys, ppoll, fds, nfds, ['ptr->i64', ts], 0, 8]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Return PAL threading, stack bounds, Darwin 64-bucket futex parking table, and socket routines.
%% Raw compact PAL sync, thread, and network routines.
% local
xa_air_rt_pal_sync_net_raw() ->
    _Th1 = xa_air_rt_pal_sync_net_options_and_poll(),
    _Th2 = xa_append_fast(xa_air_rt_pal_sync_net_messages(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_sync_net_connections(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_sync_net_sockaddr(), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_pal_sync_net_futex(), _Th4),
    _Th6 = xa_append_fast(xa_air_rt_pal_sync_net_stack_and_yield(), _Th5),
    _Th7 = xa_append_fast(xa_air_rt_pal_sync_net_auxv(), _Th6),
    _Th8 = xa_append_fast(xa_air_rt_pal_sync_net_spawn_tc(), _Th7),
    _Th9 = xa_append_fast(xa_air_rt_pal_sync_net_trampoline(), _Th8),
    xa_append_fast(xa_air_rt_pal_sync_net_threads(), _Th9).

xa_air_rt_pal_sync_net_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_pal_sync_net_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Emit the cold stock Linux ELF64 vDSO resolver. Other targets never call these helpers.
% local
xa_air_rt_pal_vdso_resolver() ->
    [
        [
            routine,
            "rt_pal_vdso_ehdr",
            nil,
            i64,
            [
                '$x9',
                [p, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]],
                ['if', ['==', p, 0], [ret, 0]],
                [while, ['!=', [load, i64, ['i64->ptr', p], 0], 0], ['set!', p, ['+', p, 8]]],
                ['set!', p, ['+', p, 8]],
                [
                    'let',
                    [[i, i64, 0]],
                    [
                        while,
                        ['<', i, 64],
                        [
                            '$x9',
                            [tag, [load, i64, ['i64->ptr', p], 0]],
                            ['if', ['==', tag, 0], [ret, 0]],
                            ['$x14', ['==', tag, 33], [load, i64, ['i64->ptr', p], 8]]
                        ],
                        ['set!', i, ['+', i, 1]],
                        ['set!', p, ['+', p, 16]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_pal_vdso_copy",
            [['$x7', dst, src, n]],
            i64,
            [
                'let',
                [[fds, ptr, [alloca, 8]]],
                ['$x12', [sys, pipe2, ['ptr->i64', fds], 524288], [ret, 0]],
                [
                    '$x9',
                    [rd, ['$x29', fds, 0], wr, ['$x29', fds, 4], got, 0],
                    ['$x15', ['==', [sys, write, wr, src, n], n], got, [sys, read, rd, dst, n]],
                    ['sys-void', close, wr],
                    ['sys-void', close, rd],
                    [ret, ['if', ['==', got, n], 1, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_vdso_symbol",
            [['$x7', page, dyn, dynsz, loadva, filesz]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                '$x9',
                [
                    hash,
                    -1,
                    symtab,
                    -1,
                    strtab,
                    -1,
                    strsz,
                    0,
                    syment,
                    0,
                    i,
                    0,
                    limit,
                    ['if', ['<', filesz, 4096], filesz, 4096]
                ],
                [
                    while,
                    ['<', i, dynsz],
                    [
                        'let*',
                        [
                            [ent, ptr, ['i64->ptr', ['$x40', page, dyn, i]]],
                            [
                                '$x2',
                                tag,
                                [load, i64, ent, 0],
                                v,
                                [load, i64, ent, 8],
                                off,
                                ['if', ['u>=', v, loadva], ['-', v, loadva], -1]
                            ]
                        ],
                        ['if', ['==', tag, 0], [break]],
                        ['$x15', ['==', tag, 4], hash, off],
                        ['$x15', ['==', tag, 5], strtab, off],
                        ['$x15', ['==', tag, 6], symtab, off],
                        ['$x15', ['==', tag, 10], strsz, v],
                        ['$x15', ['==', tag, 11], syment, v]
                    ],
                    ['set!', i, ['+', i, 16]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['==', i, dynsz],
                        ['!=', syment, 24],
                        ['<', hash, 0],
                        ['>', hash, ['-', limit, 8]],
                        ['<', symtab, 0],
                        ['>', symtab, limit],
                        ['<', strtab, 0],
                        ['>', strtab, limit],
                        ['<=', strsz, 0],
                        ['>', strsz, ['-', limit, strtab]]
                    ],
                    [ret, 0, 0]
                ],
                [
                    'let*',
                    [
                        [h, ptr, ['i64->ptr', ['+', page, hash]]],
                        [
                            '$x2',
                            buckets,
                            ['$x29', h, 0],
                            n,
                            ['$x29', h, 4],
                            arm,
                            ['arch-id'],
                            name,
                            [
                                'if',
                                ['==', arm, 1],
                                ['val->i64', [data, "rt_d_vdso_clock_a64"]],
                                ['val->i64', [data, "rt_d_vdso_clock_x64"]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['<=', buckets, 0],
                            ['<=', n, 1],
                            ['>', ['*', ['+', buckets, n], 4], ['-', ['-', limit, hash], 8]],
                            ['>', ['*', n, 24], ['-', limit, symtab]]
                        ],
                        [ret, 0, 0]
                    ],
                    ['set!', i, 1],
                    [
                        while,
                        ['<', i, n],
                        [
                            'let*',
                            [
                                [s, ptr, ['i64->ptr', ['$x40', page, symtab, ['*', i, 24]]]],
                                [
                                    '$x2',
                                    noff,
                                    ['$x29', s, 0],
                                    info,
                                    ['$x5', s, 4],
                                    shndx,
                                    [zext, i64, [load, i16, s, 6]],
                                    va,
                                    [load, i64, s, 8],
                                    sz,
                                    [load, i64, s, 16],
                                    off,
                                    ['if', ['u>=', va, loadva], ['-', va, loadva], -1]
                                ]
                            ],
                            [
                                'if',
                                [
                                    'and',
                                    ['or', ['==', info, 18], ['==', info, 34]],
                                    ['>', shndx, 0],
                                    ['<', shndx, 65280],
                                    ['>', off, 0],
                                    ['<', off, filesz],
                                    ['>', sz, 0],
                                    ['<=', sz, ['-', filesz, off]],
                                    ['or', ['==', arm, 0], ['==', ['and', off, 3], 0]],
                                    ['<', noff, strsz]
                                ],
                                [
                                    '$x9',
                                    [ns, ['$x40', page, strtab, noff], j, 0],
                                    [
                                        while,
                                        ['and', ['<', j, ['-', strsz, noff]], ['<', j, 24]],
                                        [
                                            '$x9',
                                            [a, ['$x5', ['i64->ptr', ns], j], b, ['$x5', ['i64->ptr', name], j]],
                                            ['if', ['!=', a, b], [break]],
                                            ['if', ['==', a, 0], [ret, off, sz]]
                                        ],
                                        ['set!', j, ['+', j, 1]]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [ret, 0, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_vdso_lookup",
            [[base, i64]],
            i64,
            [
                'if',
                ['or', ['<=', base, 0], ['>', base, 9223372036854710272], ['!=', ['and', base, 4095], 0]],
                [ret, 0]
            ],
            [
                'let*',
                [[bp, ptr, [alloca, 4096]], [page, i64, ['ptr->i64', bp]]],
                ['$x13', [call, "rt_pal_vdso_copy", page, base, 4096], [ret, 0]],
                [
                    '$x14',
                    [
                        'or',
                        ['!=', [zext, i64, [load, i32, bp, 0]], 1179403647],
                        ['!=', [zext, i64, [load, i16, bp, 4]], 258],
                        ['!=', ['$x5', bp, 6], 1],
                        ['!=', [zext, i64, [load, i16, bp, 16]], 3],
                        ['!=', [zext, i64, [load, i16, bp, 18]], ['if', ['==', ['arch-id'], 1], 183, 62]],
                        ['!=', [zext, i64, [load, i32, bp, 20]], 1],
                        ['!=', [zext, i64, [load, i16, bp, 52]], 64],
                        ['!=', [zext, i64, [load, i16, bp, 54]], 56]
                    ],
                    0
                ],
                [
                    '$x9',
                    [
                        phoff,
                        [load, i64, bp, 32],
                        n,
                        [zext, i64, [load, i16, bp, 56]],
                        loadva,
                        0,
                        filesz,
                        0,
                        dyn,
                        -1,
                        dynva,
                        0,
                        dynsz,
                        0,
                        i,
                        0
                    ],
                    ['$x14', ['or', ['<', phoff, 64], ['<=', n, 0], ['>', phoff, ['$x18', 4096, n, 56]]], 0],
                    [
                        while,
                        ['<', i, n],
                        [
                            'let*',
                            [
                                [p, ptr, ['i64->ptr', ['$x40', page, phoff, ['*', i, 56]]]],
                                [
                                    '$x2',
                                    tag,
                                    [zext, i64, [load, i32, p, 0]],
                                    off,
                                    [load, i64, p, 8],
                                    va,
                                    [load, i64, p, 16],
                                    sz,
                                    [load, i64, p, 32]
                                ]
                            ],
                            [
                                '$x11',
                                ['==', tag, 1],
                                [
                                    '$x14',
                                    [
                                        'or',
                                        ['!=', filesz, 0],
                                        ['!=', off, 0],
                                        ['<', va, 0],
                                        ['<', sz, ['+', phoff, ['*', n, 56]]],
                                        ['>', sz, 65536],
                                        ['<', [load, i64, p, 40], sz],
                                        ['!=', ['$x29', p, 4], 5]
                                    ],
                                    0
                                ],
                                ['$x10', loadva, va, filesz, sz]
                            ],
                            [
                                '$x11',
                                ['==', tag, 2],
                                ['if', ['or', ['!=', dyn, -1], ['<', off, 64], ['<=', sz, 0], ['!=', ['and', sz, 15], 0]], [ret, 0]],
                                ['$x10', dyn, off, dynva, va, dynsz, sz]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [
                        '$x9',
                        [limit, ['if', ['<', filesz, 4096], filesz, 4096]],
                        [
                            'if',
                            [
                                'or',
                                ['<', dyn, 0],
                                ['>', dyn, limit],
                                ['u<', dynva, loadva],
                                ['!=', ['-', dynva, loadva], dyn],
                                ['>', dynsz, ['-', limit, dyn]]
                            ],
                            [ret, 0]
                        ]
                    ],
                    [
                        'let-mv',
                        [[off, i64], [size, i64]],
                        [call, "rt_pal_vdso_symbol", page, dyn, dynsz, loadva, filesz],
                        ['if', ['==', off, 0], [ret, 0]],
                        [
                            '$x9',
                            [p, ['if', ['<', off, 4096], 4096, ['and', off, -4096]]],
                            [
                                while,
                                ['<', p, ['+', off, size]],
                                ['$x13', [call, "rt_pal_vdso_copy", page, ['+', base, p], 1], [ret, 0]],
                                ['set!', p, ['+', p, 4096]]
                            ]
                        ],
                        [ret, ['+', base, off]]
                    ]
                ]
            ]
        ]
    ].

%% Emit stock clock dispatch and its compiler-visible builtin overrides. Keep all other targets on their old paths.
% local
xa_air_rt_pal_vdso_clock() ->
    [
        [
            routine,
            "rt_pal_vdso_probe",
            [[entry, i64]],
            i64,
            ['if', ['==', ['tc-load', sandbox], 2], [ret, 0]],
            [
                impl,
                [static, [progn]],
                [
                    portable,
                    [
                        '$x9',
                        [slim, ['tc-load', 'stack-limit']],
                        [
                            '$x14',
                            ['and', ['!=', slim, 0], ['or', ['u>', slim, -8193], ['u<=', ['fp-get'], ['+', slim, 8192]]]],
                            0
                        ]
                    ]
                ]
            ],
            [
                'let-mv',
                [[old, i64], [won, b1]],
                [cas, i64, ['i64->ptr', entry], 0, 0, -1],
                ['if', ['not', won], [ret, old]],
                [
                    '$x9',
                    [fn, [call, "rt_pal_vdso_lookup", [call, "rt_pal_vdso_ehdr"]]],
                    [
                        'let',
                        [[pub, i64, ['$x13', fn, -2, fn]]],
                        ['store-rel', i64, ['i64->ptr', entry], 0, pub],
                        [
                            impl,
                            [
                                static,
                                [
                                    impl,
                                    ['x86-64', ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_vdso_clock_fn"]], 0, pub]],
                                    [portable, [progn]]
                                ]
                            ],
                            [portable, [progn]]
                        ]
                    ],
                    [ret, fn]
                ]
            ]
        ],
        [
            routine,
            "rt_pal_vdso_gettime",
            [['$x7', clk, ts_i]],
            i64,
            [
                impl,
                [static, [tailcall, "rt_pal_vdso_gettime_raw", clk, ts_i]],
                [
                    'linux-glibc',
                    ['$x13', [sext, i64, [trunc, i32, ['call-ext-raw', "clock_gettime", 0, clk, ts_i]]], [ret, 0]],
                    [ret, [sys, clock_gettime, clk, ts_i]]
                ],
                [linux, [tailcall, "rt_pal_vdso_gettime_raw", clk, ts_i]],
                [portable, [ret, [sys, clock_gettime, clk, ts_i]]]
            ]
        ],
        [
            routine,
            "rt_pal_vdso_gettime_raw",
            [['$x7', clk, ts_i]],
            i64,
            [
                impl,
                [
                    linux,
                    [
                        '$x8',
                        [
                            clo,
                            ['val->i64', [data, "rt_vdso_clock_clo"]],
                            entry,
                            ['+', clo, 8],
                            fn,
                            ['load-acq', i64, ['i64->ptr', entry], 0]
                        ],
                        ['$x13', fn, ['set!', fn, [call, "rt_pal_vdso_probe", entry]]],
                        [
                            'if',
                            [
                                'and',
                                ['>', fn, 0],
                                [
                                    '==',
                                    [
                                        sext,
                                        i64,
                                        [
                                            trunc,
                                            i32,
                                            ['val->i64', ['call-clo-raw', ['i64->val', ['or', clo, 4]], ['i64->val', clk], ['i64->val', ts_i]]]
                                        ]
                                    ],
                                    0
                                ]
                            ],
                            [ret, 0]
                        ],
                        [ret, [sys, clock_gettime, clk, ts_i]]
                    ]
                ],
                [portable, [ret, [sys, clock_gettime, clk, ts_i]]]
            ]
        ],
        [
            routine,
            "rt_b_sys_time_ns",
            nil,
            '->',
            [val],
            [attrs, noguard, 'sv-nomv'],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1s_chk_cap", 1]],
            [
                'let',
                [[tot, i64, 0]],
                [
                    impl,
                    [apple, ['set!', tot, [call, "rt_pal_clock_ns"]]],
                    [
                        linux,
                        [
                            '$x9',
                            ['ts-i', ['ptr->i64', [alloca, 16]]],
                            ['$x12', [call, "rt_pal_vdso_gettime", 1, 'ts-i'], [ret, ['fix-word', 0]]],
                            [
                                '$x9',
                                [sec, ['$x6', 'ts-i', 0], ns, ['$x6', 'ts-i', 8]],
                                [
                                    'if',
                                    ['and', ['u<', sec, 1152921504], ['u<', ns, 1000000000]],
                                    [ret, ['fix-word', [shl, ['+', ['*', sec, 1000000000], ns], 3]]]
                                ],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['u>', sec, 9223372036],
                                        ['u>=', ns, 1000000000],
                                        ['and', ['==', sec, 9223372036], ['>', ns, 854775807]]
                                    ],
                                    [ret, ['fix-word', 0]]
                                ],
                                ['set!', tot, ['+', ['*', sec, 1000000000], ns]]
                            ]
                        ]
                    ],
                    [
                        portable,
                        [
                            'let*',
                            [[ts, ptr, [alloca, 16]], [rc, i64, [sys, clock_gettime, 1, ['ptr->i64', ts]]]],
                            ['if', ['<', rc, 0], [ret, ['fix-word', 0]]],
                            ['set!', tot, ['+', ['*', [load, i64, ts, 0], 1000000000], [load, i64, ts, 8]]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['and', ['>=', tot, 0], ['==', [sar, [shl, tot, 3], 3], tot]],
                    [ret, ['fix-word', [shl, tot, 3]]]
                ],
                [ret, ['call-rt', "rt_u64_to_val", tot]]
            ]
        ],
        [
            routine,
            "rt_b_sys_wall_seconds",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 1],
            [
                '$x9',
                ['ts-i', ['ptr->i64', [alloca, 16]]],
                ['$x3', ['i64->ptr', 'ts-i'], 0, 0, 8, 0],
                ['if', ['<', [call, "rt_pal_vdso_gettime", 0, 'ts-i'], 0], [ret, ['fix-word', -8]]],
                [
                    '$x9',
                    [sec, ['$x6', 'ts-i', 0]],
                    [
                        'if',
                        ['and', ['>=', sec, 0], ['==', [sar, [shl, sec, 3], 3], sec]],
                        [ret, ['fix-word', [shl, sec, 3]]]
                    ],
                    [ret, ['fix-word', -8]]
                ]
            ]
        ]
    ].

%% Bridge Linux memory, open, RNG, clock, and futex calls to native APIs.
% local
xa_air_rt_pal_compat_memory_and_time() ->
    [
        [
            routine,
            "rt_pal_sys_mmap",
            [['$x7', addr, sz, prot, flags, fd, off]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [dfl, ['if', ['!=', ['and', flags, 1], 0], 1, 2]],
                        ['$x12', ['and', flags, 16], ['set!', dfl, ['or', dfl, 16]]],
                        ['$x15', ['!=', ['and', flags, 32], 0], dfl, ['or', dfl, 4096]],
                        [
                            '$x9',
                            [m, ['call-ext-raw', "mmap", 0, addr, sz, prot, dfl, fd, off]],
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
            [['$x7', dirfd, path, lfl, mode]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [pfl, ['and', lfl, 3]],
                        ['$x15', ['!=', ['and', lfl, 64], 0], pfl, ['or', pfl, 4]],
                        ['$x12', ['and', lfl, 128], ['set!', pfl, ['or', pfl, 512]]],
                        ['$x15', ['!=', ['and', lfl, 512], 0], pfl, ['or', pfl, 8]],
                        ['$x15', ['!=', ['and', lfl, 1024], 0], pfl, ['or', pfl, 16]],
                        ['$x12', ['and', lfl, 2048], ['set!', pfl, ['or', pfl, 32]]],
                        ['$x12', ['and', lfl, 524288], ['set!', pfl, ['or', pfl, 64]]],
                        ['$x12', ['and', lfl, 32768], ['set!', pfl, ['or', pfl, 128]]],
                        ['$x12', ['and', lfl, 16384], ['set!', pfl, ['or', pfl, 256]]],
                        ['$x12', ['and', lfl, 256], ['set!', pfl, ['or', pfl, 1024]]],
                        [
                            '$x8',
                            [
                                dfd,
                                ['if', ['==', dirfd, -100], -2, dirfd],
                                os_fl,
                                [call, "rt_pal_map_open_flags", pfl],
                                fd,
                                [sext, i64, [trunc, i32, ['call-ext-raw', "openat", 3, dfd, path, os_fl, mode]]]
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
            [['$x7', buf, n, flags]],
            i64,
            [tailcall, "rt_pal_getrandom", buf, n]
        ],
        [
            routine,
            "rt_pal_sys_clock_gettime",
            [['$x7', clk, ts_i]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            dclk,
                            ['if', ['==', clk, 1], 6, clk],
                            rc,
                            [sext, i64, [trunc, i32, ['call-ext-raw', "clock_gettime", 0, dclk, ts_i]]]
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
            [['$x7', req, 'rem']],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "nanosleep", 0, req, 'rem']]]],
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
            [['$x7', addr, op, val, ts_i, u2, v3]],
            i64,
            [
                'let',
                [[cmd, i64, ['and', op, 127]]],
                [
                    'if',
                    ['or', ['==', cmd, 0], ['==', cmd, 9]],
                    [
                        '$x13',
                        ts_i,
                        [tailcall, "rt_pal_futex_wait", addr, val, -1],
                        [
                            'let*',
                            [[tp, ptr, ['i64->ptr', ts_i]], ['$x2', sec, [load, i64, tp, 0], nsec, [load, i64, tp, 8]]],
                            ['if', ['or', ['<', sec, 0], ['<', nsec, 0], ['>=', nsec, 1000000000]], [ret, -22]],
                            [
                                '$x9',
                                [
                                    ns,
                                    [
                                        'if',
                                        ['or', ['>', sec, 9223372036], ['and', ['==', sec, 9223372036], ['>', nsec, 854775807]]],
                                        9223372036854775807,
                                        ['+', ['*', sec, 1000000000], nsec]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', cmd, 9],
                                    [
                                        '$x8',
                                        [
                                            now_ts,
                                            ['ptr->i64', [alloca, 16]],
                                            crc,
                                            [call, "rt_pal_sys_clock_gettime", ['$x12', ['and', op, 256], 0, 1], now_ts]
                                        ],
                                        ['if', ['<', crc, 0], [ret, crc]],
                                        [
                                            '$x9',
                                            [now, ['$x22', ['$x6', now_ts, 0], 1000000000, ['$x6', now_ts, 8]]],
                                            ['set!', ns, ['if', ['>', ns, now], ['-', ns, now], 0]]
                                        ]
                                    ]
                                ],
                                [tailcall, "rt_pal_futex_wait", addr, val, ns]
                            ]
                        ]
                    ]
                ],
                ['$x16', ['or', ['==', cmd, 1], ['==', cmd, 10]], "rt_pal_futex_wake", addr, val],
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
            [['$x7', fd, cmd, arg]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [dcmd, ['if', ['==', cmd, 1030], 67, ['if', ['or', ['==', cmd, 0], ['==', cmd, 1]], cmd, -1]]],
                        [
                            'if',
                            ['>=', dcmd, 0],
                            [
                                '$x9',
                                [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, dcmd, arg]]]],
                                ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                                [ret, rc]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', cmd, 2],
                        [
                            '$x9',
                            [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 2, ['and', arg, 1]]]]],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [ret, 0]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['==', cmd, 3], ['==', cmd, 4]],
                        [
                            '$x9',
                            [fl, [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 3]]]],
                            ['if', ['<', fl, 0], [tailcall, "rt_pal_neg_errno"]],
                            [
                                '$x14',
                                ['==', cmd, 3],
                                [
                                    'or',
                                    ['and', fl, 3],
                                    ['or', ['if', ['!=', ['and', fl, 4], 0], 2048, 0], ['if', ['!=', ['and', fl, 8], 0], 1024, 0]]
                                ]
                            ],
                            [
                                '$x8',
                                [
                                    nfl,
                                    [
                                        'or',
                                        ['and', fl, -13],
                                        ['or', ['$x12', ['and', arg, 2048], 4, 0], ['$x12', ['and', arg, 1024], 8, 0]]
                                    ],
                                    rc,
                                    [sext, i64, [trunc, i32, ['call-ext-raw', "fcntl", 2, fd, 4, nfl]]]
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
            [['$x7', fd, addr, addrlen, flags]],
            i64,
            [tailcall, "rt_pal_accept", fd, addr, addrlen, flags]
        ],
        [
            routine,
            "rt_pal_sys_ppoll",
            [['$x7', fds, nfds, ts_i, sm, ssz]],
            i64,
            [
                '$x13',
                ts_i,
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
            [['$x7', fds, flags]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "pipe", 0, fds]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            '$x9',
                            [
                                rfd,
                                [sext, i64, [load, i32, ['i64->ptr', fds], 0]],
                                wfd,
                                [sext, i64, [load, i32, ['i64->ptr', fds], 4]],
                                err,
                                0
                            ],
                            [
                                '$x12',
                                ['and', flags, 524288],
                                [
                                    progn,
                                    ['set!', err, [call, "rt_pal_fcntl_cloexec", rfd]],
                                    ['$x15', ['==', err, 0], err, [call, "rt_pal_fcntl_cloexec", wfd]]
                                ]
                            ],
                            [
                                '$x11',
                                ['and', ['==', err, 0], ['!=', ['and', flags, 2048], 0]],
                                ['set!', err, [call, "rt_pal_fcntl_nonblock", rfd, 1]],
                                ['$x15', ['==', err, 0], err, [call, "rt_pal_fcntl_nonblock", wfd, 1]]
                            ],
                            [
                                '$x11',
                                ['!=', err, 0],
                                ['call-void', "rt_pal_close", rfd],
                                ['call-void', "rt_pal_close", wfd],
                                [ret, err]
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
            [['$x7', dirfd, path, mode]],
            i64,
            [tailcall, "rt_pal_mkdir", path, mode]
        ],
        [
            routine,
            "rt_pal_sys_unlinkat",
            [['$x7', dirfd, path, flags]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x8',
                        [
                            dfd,
                            ['if', ['==', dirfd, -100], -2, dirfd],
                            dfl,
                            ['$x12', ['and', flags, 512], 128, 0],
                            rc,
                            [sext, i64, [trunc, i32, ['call-ext-raw', "unlinkat", 0, dfd, path, dfl]]]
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
            [['$x7', d1, src, d2, dst]],
            i64,
            [tailcall, "rt_pal_rename", src, dst]
        ],
        [
            routine,
            "rt_pal_sys_readlinkat",
            [['$x7', dirfd, path, buf, buflen]],
            i64,
            [tailcall, "rt_pal_readlink", path, buf, buflen]
        ],
        [
            routine,
            "rt_pal_sys_fchmod",
            [['$x7', fd, mode]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "fchmod", 0, fd, mode]]]],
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
            [['$x7', dirfd, path, mode, flags]],
            i64,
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
            [['$x7', pid, st_ptr, opts, ru]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "waitpid", 0, pid, st_ptr, opts]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [
                            'if',
                            ['and', ['>', rc, 0], ['!=', st_ptr, 0]],
                            [
                                '$x8',
                                [ws, ['$x29', ['i64->ptr', st_ptr], 0], lo, ['and', ws, 127]],
                                [
                                    'if',
                                    ['==', lo, 127],
                                    [
                                        '$x9',
                                        [ls, [call, "rt_pal_unmap_sig", ['and', [shr, ws, 8], 255]]],
                                        [
                                            'if',
                                            ['>', ls, 0],
                                            [store, i32, ['i64->ptr', st_ptr], 0, [trunc, i32, ['$x20', ['and', ws, -65281], ls, 8]]]
                                        ]
                                    ],
                                    [
                                        '$x12',
                                        lo,
                                        [
                                            '$x9',
                                            [ls, [call, "rt_pal_unmap_sig", lo]],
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
            [['$x7', pid, si]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "waitid", 0, 1, pid, si, 36]]]],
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
            [['$x7', pid, si]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "waitid", 0, 1, pid, si, 37]]]],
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
            [['$x7', pid, sig]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [dsig, ['if', ['==', sig, 0], 0, [call, "rt_pal_map_sig", sig]]],
                        ['if', ['<', dsig, 0], [ret, -22]],
                        [
                            '$x9',
                            [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "kill", 0, pid, dsig]]]],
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
            [['$x7', oldfd, newfd, flags]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "dup2", 0, oldfd, newfd]]]],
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
            [['$x7', fd, req, arg]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "ioctl", 2, fd, req, arg]]]],
                        ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                        [ret, rc]
                    ]
                ],
                [portable, [ret, [sys, ioctl, fd, req, arg]]]
            ]
        ],
        [routine, "rt_pal_sys_enosys0", nil, i64, [ret, -38]],
        [routine, "rt_pal_sys_enosys1", [[a0, i64]], i64, [ret, -38]],
        [routine, "rt_pal_sys_enosys2", [['$x7', a0, a1]], i64, [ret, -38]],
        [routine, "rt_pal_sys_enosys3", [['$x7', a0, a1, a2]], i64, [ret, -38]],
        [routine, "rt_pal_sys_enosys4", [['$x7', a0, a1, a2, a3]], i64, [ret, -38]],
        [routine, "rt_pal_sys_enosys5", [['$x7', a0, a1, a2, a3, a4]], i64, [ret, -38]],
        [routine, "rt_pal_sys_enosys6", [['$x7', a0, a1, a2, a3, a4, a5]], i64, [ret, -38]]
    ].

%% Translate resource IDs, signals, masks, and sigaction layouts.
% local
xa_air_rt_pal_compat_signal_layout() ->
    [
        [
            routine,
            "rt_pal_map_rlimit_res",
            [[res, i64]],
            i64,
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
            i64,
            ['if', ['or', ['<', sig, 1], ['>', sig, 31]], [ret, -1]],
            ['if', ['==', sig, 7], [ret, 10]],
            ['$x14', ['==', sig, 10], 30],
            ['$x14', ['==', sig, 12], 31],
            ['if', ['==', sig, 16], [ret, -1]],
            ['if', ['==', sig, 17], [ret, 20]],
            ['$x14', ['==', sig, 18], 19],
            ['if', ['==', sig, 19], [ret, 17]],
            ['$x14', ['==', sig, 20], 18],
            ['if', ['==', sig, 23], [ret, 16]],
            ['$x14', ['==', sig, 29], 23],
            ['if', ['==', sig, 30], [ret, -1]],
            ['if', ['==', sig, 31], [ret, 12]],
            [ret, sig]
        ],
        [
            routine,
            "rt_pal_unmap_sig",
            [[dsig, i64]],
            i64,
            ['if', ['or', ['<', dsig, 1], ['>', dsig, 31]], [ret, -1]],
            ['if', ['==', dsig, 7], [ret, -1]],
            ['if', ['==', dsig, 10], [ret, 7]],
            ['$x14', ['==', dsig, 12], 31],
            ['$x14', ['==', dsig, 16], 23],
            ['$x14', ['==', dsig, 17], 19],
            ['if', ['==', dsig, 18], [ret, 20]],
            ['$x14', ['==', dsig, 19], 18],
            ['if', ['==', dsig, 20], [ret, 17]],
            ['$x14', ['==', dsig, 23], 29],
            ['if', ['==', dsig, 29], [ret, -1]],
            ['if', ['==', dsig, 30], [ret, 10]],
            ['if', ['==', dsig, 31], [ret, 12]],
            [ret, dsig]
        ],
        [
            routine,
            "rt_pal_xlate_sigmask",
            [['$x7', m, dir]],
            i64,
            [
                '$x9',
                [out, 0, n, 1],
                [
                    while,
                    ['<=', n, 31],
                    [
                        '$x12',
                        ['and', m, [shl, 1, ['-', n, 1]]],
                        [
                            '$x9',
                            [t2, ['if', ['==', dir, 0], [call, "rt_pal_map_sig", n], [call, "rt_pal_unmap_sig", n]]],
                            ['$x15', ['>', t2, 0], out, ['$x20', out, 1, ['-', t2, 1]]]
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
            [['$x7', sig, act, oldact, sigsetsize]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [dsig, [call, "rt_pal_map_sig", sig]],
                        ['if', ['<', dsig, 0], [ret, -22]],
                        [
                            'let',
                            [['$x2', dact_i, 0, dold_i, 0], [dact_buf, ptr, [alloca, 16]], [dold_buf, ptr, [alloca, 16]]],
                            [
                                '$x12',
                                act,
                                [
                                    'let*',
                                    [
                                        [ap, ptr, ['i64->ptr', act]],
                                        ['$x2', h, [load, i64, ap, 0], lf, [load, i64, ap, 8], lm, [load, i64, ap, 24], df, 0]
                                    ],
                                    ['$x12', ['and', lf, 1], ['set!', df, ['or', df, 8]]],
                                    ['$x12', ['and', lf, 2], ['set!', df, ['or', df, 32]]],
                                    ['$x12', ['and', lf, 4], ['set!', df, ['or', df, 64]]],
                                    ['$x12', ['and', lf, 134217728], ['set!', df, ['or', df, 1]]],
                                    ['$x12', ['and', lf, 268435456], ['set!', df, ['or', df, 2]]],
                                    ['$x12', ['and', lf, 2147483648], ['set!', df, ['or', df, 4]]],
                                    ['$x12', ['and', lf, 1073741824], ['set!', df, ['or', df, 16]]],
                                    [store, i64, dact_buf, 0, h],
                                    [store, i32, dact_buf, 8, [trunc, i32, [call, "rt_pal_xlate_sigmask", lm, 0]]],
                                    [store, i32, dact_buf, 12, [trunc, i32, df]],
                                    ['set!', dact_i, ['ptr->i64', dact_buf]]
                                ]
                            ],
                            [
                                '$x12',
                                oldact,
                                [progn, [memset, dold_buf, [trunc, i8, 0], 16], ['set!', dold_i, ['ptr->i64', dold_buf]]]
                            ],
                            [
                                '$x9',
                                [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "sigaction", 0, dsig, dact_i, dold_i]]]],
                                ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                                [
                                    '$x12',
                                    oldact,
                                    [
                                        'let*',
                                        [[op, ptr, ['i64->ptr', oldact]], ['$x2', df, ['$x29', dold_buf, 12], lf, 0]],
                                        [memset, op, [trunc, i8, 0], 32],
                                        [store, i64, op, 0, [load, i64, dold_buf, 0]],
                                        ['$x12', ['and', df, 8], ['set!', lf, ['or', lf, 1]]],
                                        ['$x12', ['and', df, 32], ['set!', lf, ['or', lf, 2]]],
                                        ['$x12', ['and', df, 64], ['set!', lf, ['or', lf, 4]]],
                                        ['$x12', ['and', df, 1], ['set!', lf, ['or', lf, 134217728]]],
                                        ['$x12', ['and', df, 2], ['set!', lf, ['or', lf, 268435456]]],
                                        ['$x12', ['and', df, 4], ['set!', lf, ['or', lf, 2147483648]]],
                                        ['$x12', ['and', df, 16], ['set!', lf, ['or', lf, 1073741824]]],
                                        ['$x3', op, 8, lf, 24, [call, "rt_pal_xlate_sigmask", ['$x29', dold_buf, 8], 1]]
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
            [['$x7', res, rlim]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        '$x9',
                        [dres, [call, "rt_pal_map_rlimit_res", res]],
                        ['if', ['<', dres, 0], [ret, -22]],
                        [
                            '$x9',
                            [rc, [sext, i64, [trunc, i32, ['call-ext-raw', "getrlimit", 0, dres, rlim]]]],
                            ['if', ['<', rc, 0], [tailcall, "rt_pal_neg_errno"]],
                            [
                                'let*',
                                [[rp, ptr, ['i64->ptr', rlim]], ['$x2', cur, [load, i64, rp, 0], mx, [load, i64, rp, 8]]],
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
            [['$x7', pid, res, newlim, oldlim]],
            i64,
            [
                impl,
                [
                    apple,
                    ['$x12', pid, [ret, -38]],
                    [
                        '$x9',
                        [dres, [call, "rt_pal_map_rlimit_res", res]],
                        ['if', ['<', dres, 0], [ret, -22]],
                        [
                            '$x12',
                            oldlim,
                            ['$x9', [rc1, [call, "rt_pal_sys_getrlimit", res, oldlim]], ['$x14', ['<', rc1, 0], rc1]]
                        ],
                        [
                            '$x12',
                            newlim,
                            [
                                'let*',
                                [
                                    [np, ptr, ['i64->ptr', newlim]],
                                    [dnew, ptr, [alloca, 16]],
                                    ['$x2', cur, [load, i64, np, 0], mx, [load, i64, np, 8]]
                                ],
                                [
                                    '$x3',
                                    dnew,
                                    0,
                                    ['if', ['==', cur, -1], 9223372036854775807, cur],
                                    8,
                                    ['if', ['==', mx, -1], 9223372036854775807, mx]
                                ],
                                [
                                    '$x9',
                                    [rc2, [sext, i64, [trunc, i32, ['call-ext-raw', "setrlimit", 0, dres, ['ptr->i64', dnew]]]]],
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
            [['$x7', dirfd, path, out_buf, flags]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [
                                '$x2',
                                ddirfd,
                                ['if', ['==', dirfd, -100], -2, dirfd],
                                dflags,
                                ['$x12', ['and', flags, 256], 32, 0]
                            ],
                            [sb, ptr, [alloca, 160]],
                            [sb_i, i64, ['ptr->i64', sb]],
                            [
                                use_fstat,
                                b1,
                                [
                                    'and',
                                    ['!=', ['and', flags, 4096], 0],
                                    ['or', ['==', path, 0], ['==', ['$x5', ['i64->ptr', path], 0], 0]]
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
                            ['$x3', out, 0, ['$x29', sb, 0], 8, [load, i64, sb, 8]],
                            [store, i32, out, 16, [zext, i32, [load, i16, sb, 4]]],
                            [store, i32, out, 20, [zext, i32, [load, i16, sb, 6]]],
                            [store, i32, out, 24, [load, i32, sb, 16]],
                            [store, i32, out, 28, [load, i32, sb, 20]],
                            [
                                '$x3',
                                out,
                                48,
                                [load, i64, sb, 96],
                                72,
                                [load, i64, sb, 32],
                                80,
                                [load, i64, sb, 40],
                                88,
                                [load, i64, sb, 48],
                                96,
                                [load, i64, sb, 56],
                                104,
                                [load, i64, sb, 64],
                                112,
                                [load, i64, sb, 72]
                            ],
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
            [['$x7', dirfd, path, flags, mask, out_buf]],
            i64,
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [
                            [
                                '$x2',
                                ddirfd,
                                ['if', ['==', dirfd, -100], -2, dirfd],
                                dflags,
                                ['$x12', ['and', flags, 256], 32, 0]
                            ],
                            [sb, ptr, [alloca, 160]],
                            [sb_i, i64, ['ptr->i64', sb]],
                            [
                                use_fstat,
                                b1,
                                [
                                    'and',
                                    ['!=', ['and', flags, 4096], 0],
                                    ['or', ['==', path, 0], ['==', ['$x5', ['i64->ptr', path], 0], 0]]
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
                            [[out, ptr, ['i64->ptr', out_buf]], [sdev, i64, ['$x29', sb, 0]]],
                            [memset, out, [trunc, i8, 0], 256],
                            [store, i32, out, 0, [trunc, i32, 2047]],
                            [store, i32, out, 16, [zext, i32, [load, i16, sb, 6]]],
                            [store, i32, out, 20, [load, i32, sb, 16]],
                            [store, i32, out, 24, [load, i32, sb, 20]],
                            [store, i16, out, 28, [load, i16, sb, 4]],
                            ['$x3', out, 32, [load, i64, sb, 8], 40, [load, i64, sb, 96], 64, [load, i64, sb, 32]],
                            [store, i32, out, 72, [trunc, i32, [load, i64, sb, 40]]],
                            [store, i64, out, 80, [load, i64, sb, 80]],
                            [store, i32, out, 88, [trunc, i32, [load, i64, sb, 88]]],
                            [store, i64, out, 96, [load, i64, sb, 64]],
                            [store, i32, out, 104, [trunc, i32, [load, i64, sb, 72]]],
                            [store, i64, out, 112, [load, i64, sb, 48]],
                            [store, i32, out, 120, [trunc, i32, [load, i64, sb, 56]]],
                            [store, i32, out, 136, [trunc, i32, ['$x21', sdev, 24, 255]]],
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
%% Raw compact PAL compatibility routines.
% local
xa_air_rt_pal_compat_raw() ->
    _Th1 = xa_air_rt_pal_compat_limits_and_stat(),
    _Th2 = xa_append_fast(xa_air_rt_pal_compat_signal_layout(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_pal_compat_process(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_pal_compat_fd_and_paths(), _Th3),
    xa_append_fast(xa_air_rt_pal_compat_memory_and_time(), _Th4).

xa_air_rt_pal_compat_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_pal_compat_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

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

%% Read-only `c-bytes-view` marshaler and reader resolver (shares the 64-slot TC LIFO revocation stack with `mut-bytes`).
% local
xa_air_rt_pal_bytes_view_core() ->
    [
        [
            routine,
            "rt_ffi_cbytes_view_to_val",
            [[p, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[v, val, [call, "rt_ffi_cmutbytes_to_val", p, n]], [w, i64, ['val->i64', v]]],
                [
                    'if',
                    ['==', ['and', w, 7], 5],
                    ['let', [[op, ptr, ['i64->ptr', ['-', w, 5]]]], [store, i64, op, 8, ['or', [load, i64, op, 8], 64]]]
                ],
                [ret, v]
            ]
        ],
        [
            routine,
            "rt_mut_bytes_resolve_ro",
            [[v, val]],
            '->',
            [i64, i64],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [progn, ['call-void', "rt_sb_cap_err"], [ret, 0, 0]]],
            [
                'let',
                [[w, i64, ['val->i64', v]]],
                ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_type"], [ret, 0, 0]]],
                [
                    'let*',
                    [[op, ptr, ['i64->ptr', ['-', w, 5]]], [sub, i64, ['and', [load, i64, op, 0], 248]]],
                    ['if', ['!=', sub, 96], [progn, ['call-void', "rt_err_type"], [ret, 0, 0]]],
                    [
                        'let',
                        [
                            [raw_idx, i64, [load, i64, op, 8]],
                            [gen, i64, [load, i64, op, 16]],
                            [otc, i64, [load, i64, op, 24]],
                            [tc, i64, ['tc-load', base]]
                        ],
                        [
                            'if',
                            ['!=', otc, tc],
                            [progn, ['call-void', "rt_fatal_str", [data, "rt_d_mb_wrong_thr"]], [ret, 0, 0]]
                        ],
                        [
                            'if',
                            ['or', ['==', gen, 0], ['u>=', raw_idx, 128]],
                            [progn, ['call-void', "rt_fatal_str", [data, "rt_d_mb_revoked"]], [ret, 0, 0]]
                        ],
                        [
                            'let',
                            [[sp, ptr, ['i64->ptr', ['+', ['+', tc, 74240], ['*', ['and', raw_idx, 63], 48]]]]],
                            [
                                'if',
                                ['!=', [load, i64, sp, 16], gen],
                                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_mb_revoked"]], [ret, 0, 0]]
                            ],
                            [ret, [load, i64, sp, 24], [load, i64, sp, 32]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Zero-copy borrowed mutable output slice (`c-mut-bytes` -> `mut-bytes`, subtag 96) with LIFO TC revocation.
%% Slot table at TC+74240..77311 (64 x 48B): {prev_cleanup @0, sz=1 @8, gen @16, base @24, len @32, idx @40};
%% current stack depth at TC+74224. Automatically revoked on export-c return/trap via TC[70064] (ffi-cleanup-top).
% local
xa_air_rt_pal_mut_bytes_core() ->
    xa_append_fast(xa_air_rt_pal_bytes_view_core(), xa_append_fast(
        [
            [
                routine,
                "rt_ffi_cmutbytes_to_val",
                [[p, i64], [n, i64]],
                '->',
                [val],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_ffi_sb_cap_val"]],
                [
                    'if',
                    ['or', ['<', n, 0], ['>', n, 1073741824]],
                    [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_oob"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['>', n, 0],
                    [
                        progn,
                        [
                            'if',
                            ['==', p, 0],
                            [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_ffi_null_ptr"]], [ret, [nil]]]
                        ],
                        [call, "rt_ffi_ptr_add_raw", p, n]
                    ]
                ],
                [
                    'let*',
                    [[tc0, i64, ['tc-load', base]], [d0, i64, [load, i64, ['i64->ptr', ['+', tc0, 74224]], 0]]],
                    [
                        'if',
                        ['u>=', d0, 64],
                        [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_mb_cap"]], [ret, [nil]]]
                    ]
                ],
                [
                    'let*',
                    [
                        [obj, i64, [call, "rt_alloc", 32]],
                        [tc, i64, ['tc-load', base]],
                        [depth, i64, [load, i64, ['i64->ptr', ['+', tc, 74224]], 0]],
                        [gen, i64, 0]
                    ],
                    [
                        'if',
                        ['u>=', depth, 64],
                        [progn, ['call-void', "rt_ffi_trap_msg", [data, "rt_d_mb_cap"]], [ret, [nil]]]
                    ],
                    [
                        impl,
                        [
                            wasm32,
                            [
                                'let*',
                                [[gp, ptr, ['i64->ptr', ['sym-addr', "rt_mut_bytes_gen"]]], [g1, i64, ['+', [load, i64, gp, 0], 1]]],
                                ['if', ['==', g1, 0], ['set!', g1, 1]],
                                [store, i64, gp, 0, g1],
                                ['set!', gen, g1]
                            ]
                        ],
                        [
                            portable,
                            [
                                'let',
                                [[g1, i64, ['+', [xadd, i64, ['i64->ptr', ['sym-addr', "rt_mut_bytes_gen"]], 0, 1], 1]]],
                                [
                                    'if',
                                    ['==', g1, 0],
                                    ['set!', g1, ['+', [xadd, i64, ['i64->ptr', ['sym-addr', "rt_mut_bytes_gen"]], 0, 1], 1]]
                                ],
                                ['set!', gen, g1]
                            ],
                            [
                                'let',
                                [[sp, ptr, ['i64->ptr', ['sym-addr', "rt_ext_bytes_state"]]]],
                                [
                                    while,
                                    ['==', ['and', ['load-acq', i64, sp, 0], 2], 0],
                                    [
                                        'let',
                                        [[st, i64, ['load-acq', i64, sp, 0]]],
                                        [
                                            'if',
                                            ['==', ['and', st, 8], 0],
                                            ['let-mv', [['_o', i64], [ok, b1]], [cas, i64, sp, 0, st, ['or', st, 2]], ['if', ok, [break]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [slot, i64, ['+', ['+', tc, 74240], ['*', depth, 48]]],
                            [sp, ptr, ['i64->ptr', slot]],
                            [op, ptr, ['i64->ptr', obj]]
                        ],
                        [store, i64, sp, 0, ['tc-load', 'ffi-cleanup-top']],
                        [store, i64, sp, 8, 1],
                        [store, i64, sp, 16, gen],
                        [store, i64, sp, 24, p],
                        [store, i64, sp, 32, n],
                        [store, i64, sp, 40, depth],
                        [store, i64, ['i64->ptr', ['+', tc, 74224]], 0, ['+', depth, 1]],
                        ['tc-store', 'ffi-cleanup-top', slot],
                        [store, i64, op, 0, 8288],
                        [store, i64, op, 8, depth],
                        [store, i64, op, 16, gen],
                        [store, i64, op, 24, tc],
                        [ret, ['i64->val', ['or', obj, 5]]]
                    ]
                ]
            ],
            [
                routine,
                "rt_mut_bytes_resolve",
                [[v, val]],
                '->',
                [i64, i64],
                [attrs, noguard],
                ['if', ['==', ['tc-load', sandbox], 2], [progn, ['call-void', "rt_sb_cap_err"], [ret, 0, 0]]],
                [
                    'let',
                    [[w, i64, ['val->i64', v]]],
                    ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_err_type"], [ret, 0, 0]]],
                    [
                        'let*',
                        [[op, ptr, ['i64->ptr', ['-', w, 5]]], [sub, i64, ['and', [load, i64, op, 0], 248]]],
                        ['if', ['!=', sub, 96], [progn, ['call-void', "rt_err_type"], [ret, 0, 0]]],
                        [
                            'let',
                            [
                                [sidx, i64, [load, i64, op, 8]],
                                [gen, i64, [load, i64, op, 16]],
                                [otc, i64, [load, i64, op, 24]],
                                [tc, i64, ['tc-load', base]]
                            ],
                            [
                                'if',
                                ['!=', otc, tc],
                                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_mb_wrong_thr"]], [ret, 0, 0]]
                            ],
                            [
                                'if',
                                ['!=', ['and', sidx, 64], 0],
                                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_mb_ro"]], [ret, 0, 0]]
                            ],
                            [
                                'if',
                                ['or', ['==', gen, 0], ['u>=', sidx, 64]],
                                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_mb_revoked"]], [ret, 0, 0]]
                            ],
                            [
                                'let',
                                [[sp, ptr, ['i64->ptr', ['+', ['+', tc, 74240], ['*', sidx, 48]]]]],
                                [
                                    'if',
                                    ['!=', [load, i64, sp, 16], gen],
                                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_mb_revoked"]], [ret, 0, 0]]
                                ],
                                [ret, [load, i64, sp, 24], [load, i64, sp, 32]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_mut_bytes_p",
                [[v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let',
                    [[w, i64, ['val->i64', v]]],
                    [
                        'if',
                        [
                            'and',
                            ['==', ['and', w, 7], 5],
                            ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 96]
                        ],
                        [ret, [load, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0]],
                        [ret, [nil]]
                    ]
                ]
            ],
            [
                routine,
                "rt_mut_bytes_len",
                [[v, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let-mv',
                    [[base, i64], [blen, i64]],
                    [call, "rt_mut_bytes_resolve_ro", v],
                    [ret, ['i64->val', [shl, blen, 3]]]
                ]
            ]
        ],
        xa_append_fast(
            xa_air_rt_sub_rows(
                [
                    routine,
                    '__nm__',
                    [[v, val], [off_v, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[ow, i64, ['val->i64', off_v]]],
                        ['if', ['!=', ['and', ow, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                        [
                            'let-mv',
                            [[base, i64], [blen, i64]],
                            [call, "rt_mut_bytes_resolve_ro", v],
                            [
                                'let',
                                [[off, i64, [sar, ow, 3]]],
                                [
                                    'if',
                                    ['or', ['<', off, 0], ['<', blen, '__sz__'], ['u>', off, ['-', blen, '__sz__']]],
                                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                                ],
                                [ret, ['i64->val', [shl, [zext, i64, [load, '__ty__', ['i64->ptr', ['+', base, off]], 0]], 3]]]
                            ]
                        ]
                    ]
                ],
                ['__nm__', '__sz__', '__ty__'],
                [
                    [routine, "rt_mut_bytes_u8_at", 1, i8],
                    [routine, "rt_mut_bytes_u16_at", 2, i16],
                    [routine, "rt_mut_bytes_u32_at", 4, i32]
                ],
                nil
            ),
            [
                [
                    routine,
                    "rt_mut_bytes_i64_at",
                    [[v, val], [off_v, val]],
                    '->',
                    [val],
                    [
                        'let',
                        [[ow, i64, ['val->i64', off_v]]],
                        ['if', ['!=', ['and', ow, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                        [
                            'let-mv',
                            [[base, i64], [blen, i64]],
                            [call, "rt_mut_bytes_resolve_ro", v],
                            [
                                'let',
                                [[off, i64, [sar, ow, 3]]],
                                [
                                    'if',
                                    ['or', ['<', off, 0], ['<', blen, 8], ['u>', off, ['-', blen, 8]]],
                                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                                ],
                                [tailcall, "rt_i64_to_val", [load, i64, ['i64->ptr', ['+', base, off]], 0]]
                            ]
                        ]
                    ]
                ]
            ]
        )
    )).

%% Checked LE byte/u16/u32/i64 writers and bulk fill/copy on `mut-bytes` (zero heap allocation, nogc).
% local
xa_air_rt_pal_mut_bytes_write() ->
    xa_append_fast(xa_air_rt_sub_rows(
        [
            routine,
            '__nm__',
            [[v, val], [off_v, val], [wv_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ow, i64, ['val->i64', off_v]], [ww, i64, ['val->i64', wv_v]]],
                [
                    'if',
                    ['!=', ['and', ['or', ow, ww], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let-mv',
                    [[base, i64], [blen, i64]],
                    [call, "rt_mut_bytes_resolve", v],
                    [
                        'let',
                        [[off, i64, [sar, ow, 3]], [wv, i64, [sar, ww, 3]]],
                        [
                            'if',
                            [
                                'or',
                                ['<', off, 0],
                                ['<', blen, '__sz__'],
                                ['u>', off, ['-', blen, '__sz__']],
                                ['u>', wv, '__max__']
                            ],
                            [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                        ],
                        [store, '__ty__', ['i64->ptr', ['+', base, off]], 0, [trunc, '__ty__', wv]],
                        [ret, v]
                    ]
                ]
            ]
        ],
        ['__nm__', '__sz__', '__max__', '__ty__'],
        [
            [routine, "rt_mut_bytes_set_u8", 1, 255, i8],
            [routine, "rt_mut_bytes_set_u16", 2, 65535, i16],
            [routine, "rt_mut_bytes_set_u32", 4, 4294967295, i32]
        ],
        nil
    ), [
        [
            routine,
            "rt_mut_bytes_set_i64",
            [[v, val], [off_v, val], [wv_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ow, i64, ['val->i64', off_v]]],
                ['if', ['!=', ['and', ow, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let-mv',
                    [[base, i64], [blen, i64]],
                    [call, "rt_mut_bytes_resolve", v],
                    [
                        'let',
                        [[off, i64, [sar, ow, 3]], [raw, i64, [call, "rt_val_to_raw_i64", wv_v]]],
                        [
                            'if',
                            ['or', ['<', off, 0], ['<', blen, 8], ['u>', off, ['-', blen, 8]]],
                            [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                        ],
                        [store, i64, ['i64->ptr', ['+', base, off]], 0, raw],
                        [ret, v]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_mut_bytes_fill",
            [[v, val], [off_v, val], [cnt_v, val], [bv_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ow, i64, ['val->i64', off_v]], [cw, i64, ['val->i64', cnt_v]], [bw, i64, ['val->i64', bv_v]]],
                [
                    'if',
                    ['!=', ['and', ['or', ow, ['or', cw, bw]], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let-mv',
                    [[base, i64], [blen, i64]],
                    [call, "rt_mut_bytes_resolve", v],
                    [
                        'let',
                        [[off, i64, [sar, ow, 3]], [cnt, i64, [sar, cw, 3]], [bv, i64, [sar, bw, 3]]],
                        [
                            'if',
                            [
                                'or',
                                ['<', off, 0],
                                ['<', cnt, 0],
                                ['u>', off, blen],
                                ['u>', cnt, ['-', blen, off]],
                                ['u>', bv, 255]
                            ],
                            [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                        ],
                        ['if', ['>', cnt, 0], [memset, ['i64->ptr', ['+', base, off]], [trunc, i8, bv], cnt]],
                        [ret, v]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_mut_bytes_src_resolve",
            [[src, val]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let*',
                [[sw, i64, ['val->i64', src]], [tg, i64, ['and', sw, 7]]],
                ['if', ['==', tg, 2], [ret, ['+', ['-', sw, 2], 16], [load, i64, ['i64->ptr', ['-', sw, 2]], 8]]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', sw, 5]], 0], 248]]],
                        ['if', ['==', sub, 248], [ret, ['+', ['-', sw, 5], 16], [load, i64, ['i64->ptr', ['-', sw, 5]], 8]]],
                        ['if', ['==', sub, 96], [tailcall, "rt_mut_bytes_resolve_ro", src]],
                        ['if', ['==', sub, 64], [tailcall, "rt_ext_bytes_resolve", src]]
                    ]
                ],
                ['call-void', "rt_err_type"],
                [ret, 0, 0]
            ]
        ],
        [
            routine,
            "rt_mut_bytes_copy_from",
            [[v, val], [doff_v, val], [src, val], [soff_v, val], [cnt_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[dw, i64, ['val->i64', doff_v]], [sw, i64, ['val->i64', soff_v]], [cw, i64, ['val->i64', cnt_v]]],
                [
                    'if',
                    ['!=', ['and', ['or', dw, ['or', sw, cw]], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let-mv',
                    [[dbase, i64], [dlen, i64]],
                    [call, "rt_mut_bytes_resolve", v],
                    [
                        'let-mv',
                        [[sbase, i64], [slen, i64]],
                        [call, "rt_mut_bytes_src_resolve", src],
                        [
                            'let',
                            [[doff, i64, [sar, dw, 3]], [soff, i64, [sar, sw, 3]], [cnt, i64, [sar, cw, 3]]],
                            [
                                'if',
                                [
                                    'or',
                                    ['<', doff, 0],
                                    ['<', soff, 0],
                                    ['<', cnt, 0],
                                    ['u>', doff, dlen],
                                    ['u>', cnt, ['-', dlen, doff]],
                                    ['u>', soff, slen],
                                    ['u>', cnt, ['-', slen, soff]]
                                ],
                                [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                            ],
                            [
                                'if',
                                ['>', cnt, 0],
                                [
                                    'let',
                                    [[dp, i64, ['+', dbase, doff]], [sp, i64, ['+', sbase, soff]]],
                                    ['if', ['==', dp, sp], [ret, v]],
                                    [
                                        'if',
                                        ['and', ['u>', dp, sp], ['u<', ['-', dp, sp], cnt]],
                                        [
                                            'let',
                                            [['rem', i64, cnt]],
                                            [
                                                while,
                                                ['>=', 'rem', 8],
                                                ['set!', 'rem', ['-', 'rem', 8]],
                                                [store, i64, ['i64->ptr', ['+', dp, 'rem']], 0, [load, i64, ['i64->ptr', ['+', sp, 'rem']], 0]]
                                            ],
                                            [
                                                while,
                                                ['>', 'rem', 0],
                                                ['set!', 'rem', ['-', 'rem', 1]],
                                                [store, i8, ['i64->ptr', ['+', dp, 'rem']], 0, [load, i8, ['i64->ptr', ['+', sp, 'rem']], 0]]
                                            ]
                                        ],
                                        [
                                            progn,
                                            [
                                                'if',
                                                ['u<=', cnt, 64],
                                                [
                                                    impl,
                                                    ['x86-64', [tailcall, "rt_w1f_u8_copy_short", v, dp, sp, cnt]],
                                                    [aarch64, [tailcall, "rt_w1f_u8_copy_short", v, dp, sp, cnt]],
                                                    [portable, [progn]]
                                                ],
                                                [
                                                    'if',
                                                    ['or', ['u>', dp, sp], ['u>=', ['-', sp, dp], cnt], ['u>=', ['-', sp, dp], 128]],
                                                    [
                                                        impl,
                                                        ['x86-64', [tailcall, "rt_w1f_u8_copy_avx_ret", v, dp, sp, cnt]],
                                                        [aarch64, [tailcall, "rt_w1f_u8_copy_avx_ret", v, dp, sp, cnt]],
                                                        [portable, [progn]]
                                                    ]
                                                ]
                                            ],
                                            [memcpy, ['i64->ptr', dp], ['i64->ptr', sp], cnt]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, v]
                        ]
                    ]
                ]
            ]
        ]
    ]).

%% Root-drop invalidation for `--lib` idle-trim baseline (`TC+73800`: bits 0..47 live bytes, 48..55 countdown,
%% 56..59 backoff exponent, 63 root-dirty). Wrapping any `prev` in a retaining cons `(cons prev x)` / `(cons x prev)`
%% returns early as a 0-GC no-op. Otherwise, direct LOS or `>= 64 KiB` old-gen drops zero `TC+73800`/`TC+70136`
%% (matching automatic exit-trim); `>= 64 KiB` `sbin` slabs, `>= 64 KiB` `ext-bytes` root drops (with a different
%% backing string), and `>= 64 KiB` map/vec structural shrinks reset backoff (`idle0 | b63`); all other drops set
%% bit 63 (`idle_raw | b63`) without causing automatic exit-trim storms or defeating exponential backoff.
% local
xa_air_rt_pal_lib_drop_idle_routines() ->
    [[
        routine,
        "rt_lib_drop_idle_if_ten",
        [['$x7', tc, prev, v]],
        '->',
        nil,
        [attrs, noguard],
        [
            impl,
            [wasm32, [ret]],
            [
                portable,
                [
                    'let*',
                    [
                        [p73, ptr, ['i64->ptr', ['+', tc, 73800]]],
                        [idle_raw, i64, [load, i64, p73, 0]],
                        [idle0, i64, ['and', idle_raw, 281474976710655]],
                        [ptg, i64, ['and', prev, 7]]
                    ],
                    ['if', ['or', ['==', prev, v], ['==', idle0, 0], ['u>=', ['-', ptg, 1], 6]], [ret]],
                    [
                        'if',
                        ['==', ['and', v, 7], 1],
                        [
                            'let',
                            [[cvo, i64, ['-', v, 1]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', cvo, 0],
                                    [
                                        'or',
                                        ['==', [load, i64, ['i64->ptr', cvo], 8], prev],
                                        ['==', [load, i64, ['i64->ptr', cvo], 16], prev]
                                    ]
                                ],
                                [ret]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [obj, i64, ['-', prev, ptg]],
                            [hdr, i64, ['$x12', obj, [load, i64, ['i64->ptr', obj], 0], 0]],
                            [os, i64, ['tc-load', 'old-start']],
                            [olen, i64, ['if', ['!=', os, 0], ['-', ['tc-load', 'old-end'], os], 0]],
                            [in_old, b1, ['u<', ['-', obj, os], olen]],
                            [psub, i64, ['and', hdr, 248]],
                            [b63, i64, -9223372036854775808],
                            [out, i64, 1]
                        ],
                        [
                            'if',
                            ['or', ['!=', ['and', hdr, 4], 0], ['and', in_old, ['u>=', [shr, hdr, 8], 65536]]],
                            ['set!', out, 0],
                            [
                                'if',
                                ['==', psub, 144],
                                ['set!', out, ['or', ['if', ['u>=', [shr, hdr, 8], 65536], idle0, idle_raw], b63]],
                                [
                                    'if',
                                    ['==', psub, 64],
                                    [
                                        'let*',
                                        [
                                            [sb, i64, [load, i64, ['i64->ptr', obj], 8]],
                                            [vtg, i64, ['and', v, 7]],
                                            [vo, i64, ['if', ['u<', ['-', vtg, 1], 6], ['-', v, vtg], 0]],
                                            [
                                                same_eb,
                                                b1,
                                                [
                                                    'and',
                                                    ['!=', vo, 0],
                                                    ['==', vtg, 5],
                                                    ['==', ['and', [load, i64, ['i64->ptr', vo], 0], 248], 64],
                                                    ['==', [load, i64, ['i64->ptr', vo], 8], sb]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['not', same_eb],
                                            [
                                                'let',
                                                [[eb_big, b1, ['==', 0, 1]]],
                                                [
                                                    'if',
                                                    ['==', ['and', sb, 7], 2],
                                                    [
                                                        'let',
                                                        [[sp, i64, ['-', sb, 2]]],
                                                        [
                                                            'if',
                                                            ['!=', sp, 0],
                                                            [
                                                                'let',
                                                                [[sh, i64, [load, i64, ['i64->ptr', sp], 0]]],
                                                                ['if', ['or', ['!=', ['and', sh, 4], 0], ['and', ['or', ['==', ['and', sh, 248], 144], ['u<', ['-', sp, os], olen]], ['u>=', [shr, sh, 8], 65536]]], ['set!', eb_big, ['==', 0, 0]]]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                ['set!', out, ['or', ['if', eb_big, idle0, idle_raw], b63]]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', ['and', [shr, 577282354, [shr, psub, 3]], 1], 0],
                                        ['if', in_old, ['set!', out, ['or', idle_raw, b63]]],
                                        [
                                            'let*',
                                            [
                                                [ns, i64, ['tc-load', 'nursery-start']],
                                                [nlen, i64, ['if', ['!=', ns, 0], ['-', ['tc-load', 'nursery-end'], ns], 0]]
                                            ],
                                            [
                                                'if',
                                                ['or', in_old, ['u<', ['-', obj, ns], nlen]],
                                                [
                                                    'let*',
                                                    [
                                                        [vtg, i64, ['and', v, 7]],
                                                        [vo, i64, ['if', ['u<', ['-', vtg, 1], 6], ['-', v, vtg], 0]],
                                                        [drop_big, b1, ['==', 0, 1]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['==', ptg, 5], ['or', ['==', psub, 168], ['==', psub, 104]]],
                                                        [
                                                            'let*',
                                                            [
                                                                [plen, i64, [load, i64, ['i64->ptr', obj], 8]],
                                                                [same, b1, ['and', ['!=', vo, 0], ['==', vtg, 5], ['==', ['and', [load, i64, ['i64->ptr', vo], 0], 248], psub]]],
                                                                [vlen, i64, ['if', same, [load, i64, ['i64->ptr', vo], 8], 0]],
                                                                [min_drop, i64, ['if', ['==', psub, 168], 2048, 8192]]
                                                            ],
                                                            [
                                                                'if',
                                                                ['and', ['u>', plen, vlen], ['u>=', ['-', plen, vlen], min_drop]],
                                                                ['set!', drop_big, ['==', 0, 0]]
                                                            ]
                                                        ]
                                                    ],
                                                    ['set!', out, ['or', ['if', drop_big, idle0, idle_raw], b63]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', out, 1],
                            [
                                progn,
                                [store, i64, p73, 0, out],
                                ['if', ['==', out, 0], [store, i64, ['i64->ptr', ['+', tc, 70136]], 0, 0]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]].

%% Fast/slow split for automatic post-call trim on outermost `--lib` C-FFI exit.
% local
xa_air_rt_pal_lib_exit_trim_routines() ->
    (xa_air_rt_pal_lib_drop_idle_routines() ++ [
    [
        routine,
        "rt_lib_exit_maybe_trim_slow",
        nil,
        '->',
        nil,
        [attrs, noguard],
        [
            impl,
            [windows, [ret]],
            [wasm32, [ret]],
            [
                portable,
                [
                    'let*',
                    [
                        [
                            '$x2',
                            tc,
                            ['tc-load', base],
                            hp,
                            ['hp-get'],
                            ns,
                            ['tc-load', 'nursery-start'],
                            ne,
                            ['tc-load', 'nursery-end'],
                            os,
                            ['tc-load', 'old-start'],
                            oe,
                            ['tc-load', 'old-end'],
                            ob,
                            ['tc-load', 'old-bump'],
                            as,
                            ['and', ['tc-load', 'old-alt-start'], -2],
                            ae,
                            ['tc-load', 'old-alt-end'],
                            m48,
                            281474976710655,
                            u_nur,
                            ['if', ['and', ['!=', ns, 0], ['u>=', hp, ns], ['u<=', hp, ne]], ['-', hp, ns], 0],
                            u_old,
                            ['if', ['and', ['!=', os, 0], ['u>=', ob, os], ['u<=', ob, oe]], ['-', ob, os], 0],
                            u_los,
                            [load, i64, ['i64->ptr', ['+', tc, 69992]], 0],
                            u_ten,
                            ['if', ['u>', u_old, ['-', m48, u_los]], m48, ['+', u_old, u_los]],
                            f_nur,
                            ['if', ['and', ['!=', ns, 0], ['u>=', hp, ns], ['u<=', hp, ne]], ['-', ne, hp], 0],
                            f_old,
                            ['if', ['and', ['!=', os, 0], ['u>=', ob, os], ['u<=', ob, oe]], ['-', oe, ob], 0],
                            f_alt,
                            ['if', ['and', ['!=', as, 0], ['u>', ae, as]], ['-', ae, as], 0],
                            nsz_cur,
                            ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0],
                            base_thr,
                            ['if', ['u<=', nsz_cur, 4194304], 4194304, ['if', ['u>', nsz_cur, 8388608], 8388608, nsz_cur]],
                            idle_raw,
                            [load, i64, ['i64->ptr', ['+', tc, 73800]], 0],
                            idle0,
                            ['and', idle_raw, m48],
                            idle_live,
                            ['if', ['u<', u_ten, idle0], u_ten, idle0],
                            thr0,
                            ['if', ['u>', idle_live, 140737488355327], m48, [shl, idle_live, 1]],
                            thr,
                            ['if', ['u>', thr0, base_thr], thr0, base_thr],
                            delta_ten,
                            ['if', ['u>', u_ten, idle_live], ['-', u_ten, idle_live], 0]
                        ],
                        [ad0, b1, ['==', ['tc-load', 'arena-depth'], 0]],
                        [need_gc, b1, ['and', ad0, ['or', ['u>', u_nur, thr], ['u>', delta_ten, thr]]]],
                        ['$x2', pool_b, 0, nf, 8388608, nf_loc, 8388608]
                    ],
                    [
                        'if',
                        ['u<', u_ten, idle0],
                        [store, i64, ['i64->ptr', ['+', tc, 73800]], 0, ['or', u_ten, ['and', idle_raw, -281474976710656]]]
                    ],
                    [
                        impl,
                        [
                            'linux-kernel',
                            ['set!', pool_b, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_slab_pool"]], 16]]
                        ]
                    ],
                    [impl, [apple, [progn, ['$x10', nf, 2097152, nf_loc, 4194304]]]],
                    [
                        'let*',
                        [
                            [
                                ep,
                                i64,
                                [
                                    'if',
                                    ['u>', nsz_cur, nf_loc],
                                    [
                                        'or',
                                        ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1],
                                        4611686018427387904
                                    ],
                                    ['+', ['tc-load', 'gc-major-cnt'], 1]
                                ]
                            ],
                            [
                                loc_trim,
                                b1,
                                [
                                    'and',
                                    ad0,
                                    ['!=', ep, ['$x6', ['+', tc, 70136], 0]],
                                    ['or', ['u>', f_old, 4194304], ['u>', f_alt, 4194304], ['u>', f_nur, nf_loc]]
                                ]
                            ]
                        ],
                        [
                            '$x11',
                            ['and', ['not', need_gc], ['not', loc_trim]],
                            ['if', ['u>', pool_b, 0], [impl, ['linux-kernel', [call, "rt_w1s_slab_pool_op", 2, 0, 0]]]],
                            ['if', ad0, [store, i64, ['i64->ptr', ['+', tc, 70136]], 0, ep]],
                            [ret]
                        ]
                    ],
                    [
                        '$x11',
                        need_gc,
                        ['tc-store', 'is-major', 1],
                        ['call-void', "rt_gc_run"],
                        [
                            '$x8',
                            [l1, ['tc-load', 'gc-bytes-live'], l2, [load, i64, ['i64->ptr', ['+', tc, 69992]], 0]],
                            [
                                store,
                                i64,
                                ['i64->ptr', ['+', tc, 73800]],
                                0,
                                ['if', ['u>', l1, ['-', m48, l2]], m48, ['+', l1, l2]]
                            ]
                        ]
                    ],
                    [
                        '$x8',
                        [
                            '_n',
                            [call, "rt_lib_trim_tc_unused", tc, ['hp-get'], 2097152, nf],
                            ns2,
                            ['tc-load', 'nursery-start'],
                            ne2,
                            ['tc-load', 'nursery-end'],
                            nsz2,
                            ['if', ['and', ['!=', ns2, 0], ['u>', ne2, ns2]], ['-', ne2, ns2], 0],
                            ep2,
                            [
                                'if',
                                ['u>', nsz2, nf_loc],
                                [
                                    'or',
                                    ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1],
                                    4611686018427387904
                                ],
                                ['+', ['tc-load', 'gc-major-cnt'], 1]
                            ]
                        ],
                        [
                            impl,
                            [
                                apple,
                                [
                                    'let',
                                    [[rlo, i64, [load, i64, ['i64->ptr', ['+', tc, 73776]], 0]]],
                                    ['if', ['and', ['!=', rlo, 0], ['u>=', rlo, ['hp-get']], ['u<', rlo, ['hl-get']]], ['hl-set', rlo]]
                                ]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 70136]], 0, ep2],
                        [ret]
                    ]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_lib_exit_maybe_trim",
        nil,
        '->',
        nil,
        [attrs, noguard],
        [
            impl,
            [windows, [ret]],
            [wasm32, [ret]],
            [
                portable,
                [
                    '$x8',
                    [
                        tc,
                        ['tc-load', base],
                        ep,
                        ['+', ['tc-load', 'gc-major-cnt'], 1],
                        pool_b,
                        0,
                        ns,
                        ['tc-load', 'nursery-start'],
                        nsz,
                        ['-', ['tc-load', 'nursery-end'], ns],
                        u_nur,
                        ['-', ['hp-get'], ns],
                        u_old,
                        ['-', ['tc-load', 'old-bump'], ['tc-load', 'old-start']],
                        nf_loc,
                        8388608
                    ],
                    [
                        impl,
                        [
                            'linux-kernel',
                            ['set!', pool_b, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_slab_pool"]], 16]]
                        ]
                    ],
                    [impl, [apple, ['set!', nf_loc, 4194304]]],
                    [
                        'if',
                        [
                            'and',
                            ['==', ep, ['$x6', ['+', tc, 70136], 0]],
                            ['==', [load, i64, ['i64->ptr', ['+', tc, 69704]], 0], 0],
                            ['==', pool_b, 0],
                            ['u<=', nsz, nf_loc],
                            ['u<=', u_nur, 4194304],
                            ['u<=', u_old, 4194304]
                        ],
                        [ret]
                    ],
                    [tailcall, "rt_lib_exit_maybe_trim_slow"]
                ]
            ]
        ]
    ]
]).

%% No-TC shallow Tier-0 FFI fast-path helpers (return sentinel 15 to bail cleanly to general trampoline).
% local
xa_air_rt_pal_lib_fast_routines() ->
    [
        [
            routine,
            "rt_lib_ffi_find_byte",
            [[pv, val], [ov, val], [ev, val], [cv, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [wp, ['val->i64', pv], wo, ['val->i64', ov], we, ['val->i64', ev], wc, ['val->i64', cv]],
                [
                    '$x14',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wp, wo], ['or', we, wc]], 7], 0],
                        ['<=', wp, 0],
                        ['<', wo, 0],
                        ['<', we, wo],
                        ['u>', we, 2147483648],
                        ['u>', wc, 2040]
                    ],
                    ['i64->val', 15]
                ],
                [
                    'let',
                    [
                        [sp, ptr, ['i64->ptr', [shr, wp, 3]]],
                        ['$x2', pos, [shr, wo, 3], slen, [shr, we, 3], target, [shr, wc, 3]]
                    ],
                    ['$x14', ['>', ['-', slen, pos], 1024], ['i64->val', 15]],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'if',
                                ['<=', ['+', pos, 16], slen],
                                [
                                    'let',
                                    [[vt, [vec, i8, 16], [vbcast, [vec, i8, 16], target]]],
                                    [
                                        while,
                                        ['<=', ['+', pos, 32], slen],
                                        [
                                            'let*',
                                            [
                                                [v0, [vec, i8, 16], [veq, [vload, [vec, i8, 16], sp, pos], vt]],
                                                [v1, [vec, i8, 16], [veq, [vload, [vec, i8, 16], sp, ['+', pos, 16]], vt]]
                                            ],
                                            [
                                                'if',
                                                ['!=', [vmask, [vor, v0, v1]], 0],
                                                [
                                                    'let',
                                                    [[ma, i64, [vmask, v0]]],
                                                    [
                                                        'if',
                                                        ['!=', ma, 0],
                                                        [ret, ['fix-word', [shl, ['+', pos, [ctz, ma]], 3]]],
                                                        [ret, ['fix-word', [shl, ['+', ['+', pos, 16], [ctz, [vmask, v1]]], 3]]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['set!', pos, ['+', pos, 32]]
                                    ],
                                    [
                                        'if',
                                        ['<=', ['+', pos, 16], slen],
                                        [
                                            '$x9',
                                            [m, [vmask, [veq, [vload, [vec, i8, 16], sp, pos], vt]]],
                                            ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]],
                                            ['set!', pos, ['+', pos, 16]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [portable, [progn]]
                    ],
                    [
                        while,
                        ['<', pos, slen],
                        ['if', ['==', [zext, i64, [load, i8, sp, pos]], target], [ret, ['fix-word', [shl, pos, 3]]]],
                        ['set!', pos, ['+', pos, 1]]
                    ],
                    [ret, ['i64->val', -8]]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ffi_crc32c",
            [[pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [wp, ['val->i64', pv], wn, ['val->i64', nv]],
                [
                    '$x14',
                    ['or', ['!=', ['and', ['or', wp, wn], 7], 0], ['<=', wp, 0], ['u>', wn, 2147483648]],
                    ['i64->val', 15]
                ],
                [
                    '$x9',
                    [c, [call, "rt_crc32c_raw", 0, [shr, wp, 3], [shr, wn, 3]]],
                    [ret, ['fix-word', [shl, ['and', c, 4294967295], 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ffi_memeq",
            [[p1v, val], [o1v, val], [p2v, val], [o2v, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [
                    wp1,
                    ['val->i64', p1v],
                    wo1,
                    ['val->i64', o1v],
                    wp2,
                    ['val->i64', p2v],
                    wo2,
                    ['val->i64', o2v],
                    wn,
                    ['val->i64', nv]
                ],
                [
                    '$x14',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wp1, wo1], ['or', wp2, ['or', wo2, wn]]], 7], 0],
                        ['<=', wp1, 0],
                        ['<=', wp2, 0],
                        ['<=', wo1, ['-', 0, wp1]],
                        ['<=', wo2, ['-', 0, wp2]],
                        ['u>', wn, 2147483648]
                    ],
                    ['i64->val', 15]
                ],
                [
                    '$x8',
                    [n, [shr, wn, 3], a1, ['+', [shr, wp1, 3], [sar, wo1, 3]], a2, ['+', [shr, wp2, 3], [sar, wo2, 3]]],
                    [
                        'if',
                        ['or', ['==', n, 0], ['==', a1, a2]],
                        [ret, [load, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0]]
                    ],
                    ['$x14', ['>', n, 1024], ['i64->val', 15]],
                    [
                        'let',
                        [[p1, ptr, ['i64->ptr', a1]], [p2, ptr, ['i64->ptr', a2]], [i, i64, 0]],
                        [
                            impl,
                            [
                                'x86-64',
                                [
                                    while,
                                    ['<=', ['+', i, 16], n],
                                    [
                                        'if',
                                        ['!=', [vmask, [veq, [vload, [vec, i8, 16], p1, i], [vload, [vec, i8, 16], p2, i]]], 65535],
                                        [ret, [nil]]
                                    ],
                                    ['set!', i, ['+', i, 16]]
                                ]
                            ],
                            [portable, [progn]]
                        ],
                        [
                            while,
                            ['<=', ['+', i, 8], n],
                            ['if', ['!=', [load, i64, p1, i], [load, i64, p2, i]], [ret, [nil]]],
                            ['set!', i, ['+', i, 8]]
                        ],
                        [
                            while,
                            ['<', i, n],
                            ['if', ['!=', [zext, i64, [load, i8, p1, i]], [zext, i64, [load, i8, p2, i]]], [ret, [nil]]],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, [load, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ffi_memcpy",
            [[dstv, val], [srcv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [wd, ['val->i64', dstv], ws, ['val->i64', srcv], wn, ['val->i64', nv]],
                [
                    '$x14',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wd, ws], wn], 7], 0],
                        ['<=', wd, 0],
                        ['<=', ws, 0],
                        ['u>', wn, 8192]
                    ],
                    ['i64->val', 15]
                ],
                [
                    '$x9',
                    [d, [shr, wd, 3], s, [shr, ws, 3], n, [shr, wn, 3]],
                    ['if', ['==', n, 0], [ret, nv]],
                    [
                        'let',
                        [[dp, ptr, ['i64->ptr', d]], [sp, ptr, ['i64->ptr', s]]],
                        [
                            'if',
                            ['u<=', n, 64],
                            [
                                progn,
                                [
                                    'if',
                                    ['u<=', n, 8],
                                    [
                                        'if',
                                        ['u>=', n, 4],
                                        [
                                            'let',
                                            [[a0, i32, [load, i32, sp, 0]], [a1, i32, [load, i32, sp, ['-', n, 4]]]],
                                            [store, i32, dp, 0, a0],
                                            [store, i32, dp, ['-', n, 4], a1],
                                            [ret, nv]
                                        ],
                                        [
                                            'if',
                                            ['u>=', n, 2],
                                            [
                                                'let',
                                                [[a0, i16, [load, i16, sp, 0]], [a1, i16, [load, i16, sp, ['-', n, 2]]]],
                                                [store, i16, dp, 0, a0],
                                                [store, i16, dp, ['-', n, 2], a1],
                                                [ret, nv]
                                            ],
                                            [progn, [store, i8, dp, 0, [load, i8, sp, 0]], [ret, nv]]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['u<=', n, 16],
                                    [
                                        '$x9',
                                        [b0, [load, i64, sp, 0], b1, [load, i64, sp, ['-', n, 8]]],
                                        ['$x3', dp, 0, b0, ['-', n, 8], b1],
                                        [ret, nv]
                                    ]
                                ],
                                [
                                    'if',
                                    ['u<=', n, 32],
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
                                                [ret, nv]
                                            ]
                                        ],
                                        [portable, [progn, [memcpy, dp, sp, n], [ret, nv]]]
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
                                                [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, 16]],
                                                [v2, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 32]]],
                                                [v3, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 16]]]
                                            ],
                                            [vstore, [vec, i8, 16], dp, 0, v0],
                                            [vstore, [vec, i8, 16], dp, 16, v1],
                                            [vstore, [vec, i8, 16], dp, ['-', n, 32], v2],
                                            [vstore, [vec, i8, 16], dp, ['-', n, 16], v3],
                                            [ret, nv]
                                        ]
                                    ],
                                    [portable, [progn, [memcpy, dp, sp, n], [ret, nv]]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                impl,
                                [
                                    'x86-64',
                                    [
                                        while,
                                        ['<=', ['+', i, 32], n],
                                        [
                                            'let',
                                            [
                                                [v0, [vec, i8, 16], [vload, [vec, i8, 16], sp, i]],
                                                [v1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['+', i, 16]]]
                                            ],
                                            [vstore, [vec, i8, 16], dp, i, v0],
                                            [vstore, [vec, i8, 16], dp, ['+', i, 16], v1]
                                        ],
                                        ['set!', i, ['+', i, 32]]
                                    ],
                                    [
                                        'if',
                                        ['<', i, n],
                                        [
                                            'let',
                                            [
                                                [t0, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 32]]],
                                                [t1, [vec, i8, 16], [vload, [vec, i8, 16], sp, ['-', n, 16]]]
                                            ],
                                            [vstore, [vec, i8, 16], dp, ['-', n, 32], t0],
                                            [vstore, [vec, i8, 16], dp, ['-', n, 16], t1]
                                        ]
                                    ]
                                ],
                                [portable, [memcpy, dp, sp, n]]
                            ],
                            [ret, nv]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_lib_ffi_memset",
            [[dstv, val], [bv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [wd, ['val->i64', dstv], wb, ['val->i64', bv], wn, ['val->i64', nv]],
                [
                    '$x14',
                    [
                        'or',
                        ['!=', ['and', ['or', ['or', wd, wb], wn], 7], 0],
                        ['<=', wd, 0],
                        ['u>', wb, 2040],
                        ['u>', wn, 8192]
                    ],
                    ['i64->val', 15]
                ],
                [
                    'let',
                    [[dp, ptr, ['i64->ptr', [shr, wd, 3]]], ['$x2', b, [shr, wb, 3], n, [shr, wn, 3]]],
                    ['if', ['==', n, 0], [ret, nv]],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'if',
                                ['u>=', n, 16],
                                [
                                    'let',
                                    [[vt, [vec, i8, 16], [vbcast, [vec, i8, 16], b]], [i, i64, 0]],
                                    [
                                        while,
                                        ['<=', ['+', i, 32], n],
                                        [vstore, [vec, i8, 16], dp, i, vt],
                                        [vstore, [vec, i8, 16], dp, ['+', i, 16], vt],
                                        ['set!', i, ['+', i, 32]]
                                    ],
                                    ['$x11', ['<=', ['+', i, 16], n], [vstore, [vec, i8, 16], dp, i, vt], ['set!', i, ['+', i, 16]]],
                                    ['if', ['<', i, n], [vstore, [vec, i8, 16], dp, ['-', n, 16], vt]],
                                    [ret, nv]
                                ]
                            ]
                        ],
                        [portable, [progn, [memset, dp, [trunc, i8, b], n], [ret, nv]]]
                    ],
                    [
                        '$x9',
                        [w, ['*', b, 72340172838076673]],
                        ['$x11', ['u>=', n, 8], ['$x3', dp, 0, w, ['-', n, 8], w], [ret, nv]],
                        [
                            'if',
                            ['u>=', n, 4],
                            [
                                'let',
                                [[w32, i32, [trunc, i32, w]]],
                                [store, i32, dp, 0, w32],
                                [store, i32, dp, ['-', n, 4], w32],
                                [ret, nv]
                            ]
                        ],
                        [
                            'if',
                            ['u>=', n, 2],
                            [
                                'let',
                                [[w16, i16, [trunc, i16, w]]],
                                [store, i16, dp, 0, w16],
                                [store, i16, dp, ['-', n, 2], w16],
                                [ret, nv]
                            ]
                        ],
                        [store, i8, dp, 0, [trunc, i8, b]],
                        [ret, nv]
                    ]
                ]
            ]
        ]
    ].

%% Zero-copy raw-pointer CRC32C, XXH64, and SIMD byte-search FFI routines.
% local
xa_air_rt_pal_ffi_buf_scan() ->
    xa_air_rt_pal_ffi_expand(
        [
            [
                routine,
                "rt_ffi_crc32c",
                [[pv, val], [nv, val]],
                '->',
                [val],
                [attrs, noguard],
                '__sb__',
                [
                    impl,
                    [wasm32, [tailcall, "rt_ffi_crc32c_slow", pv, nv]],
                    [
                        portable,
                        [
                            'let',
                            [[wp, i64, ['val->i64', pv]], [wn, i64, ['val->i64', nv]]],
                            [
                                'if',
                                ['and', ['==', ['and', ['or', wp, wn], 7], 0], ['>', wp, 0], ['u<=', wn, 2147483648]],
                                [
                                    'let',
                                    [[c, i64, [call, "rt_crc32c_raw", 0, [shr, wp, 3], [shr, wn, 3]]]],
                                    [ret, ['fix-word', [shl, ['and', c, 4294967295], 3]]]
                                ]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_ffi_crc32c_slow", pv, nv]
            ],
            [
                routine,
                "rt_ffi_crc32c_slow",
                [[pv, val], [nv, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [n, i64, [call, "rt_ffi_val_to_i64", nv]]],
                    ['if', ['==', p, 0], '__nul__'],
                    ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                    ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", p, n]],
                    [ret, ['fix-word', [shl, ['and', [call, "rt_crc32c_raw", 0, p, n], 4294967295], 3]]]
                ]
            ],
            [
                routine,
                "rt_ffi_xxh64",
                [[pv, val], [nv, val], [seedv, val]],
                '->',
                [val],
                [attrs, noguard],
                '__sb__',
                [
                    impl,
                    [wasm32, [tailcall, "rt_ffi_xxh64_slow", pv, nv, seedv]],
                    [
                        portable,
                        [
                            'let',
                            [[wp, i64, ['val->i64', pv]], [wn, i64, ['val->i64', nv]], [wk, i64, ['val->i64', seedv]]],
                            [
                                'if',
                                ['and', ['==', ['and', ['or', ['or', wp, wn], wk], 7], 0], ['>', wp, 0], ['u<=', wn, 2147483648]],
                                [
                                    'let',
                                    [
                                        [
                                            h,
                                            i64,
                                            [
                                                call,
                                                "rt_w1d_xxh64_core",
                                                ['i64->ptr', [shr, wp, 3]],
                                                [shr, wn, 3],
                                                [sar, wk, 3],
                                                -7046029288634856825,
                                                -4417276706812531889
                                            ]
                                        ]
                                    ],
                                    [tailcall, "rt_w1d_u64_to_val", h]
                                ]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_ffi_xxh64_slow", pv, nv, seedv]
            ],
            [
                routine,
                "rt_ffi_xxh64_slow",
                [[pv, val], [nv, val], [seedv, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                        [n, i64, [call, "rt_ffi_val_to_i64", nv]],
                        [tk, i64, ['and', ['val->i64', seedv], 7]]
                    ],
                    ['if', ['and', ['!=', tk, 0], ['!=', tk, 6]], [tailcall, "rt_w1d_err_not_num_val"]],
                    [
                        'let',
                        [
                            [
                                k,
                                i64,
                                ['if', ['==', tk, 0], [sar, ['val->i64', seedv], 3], [call, "rt_w1d_val_to_low_u64", seedv]]
                            ]
                        ],
                        ['if', ['==', p, 0], '__nul__'],
                        ['if', ['or', ['<', n, 0], ['u>', n, 268435456]], '__oob__'],
                        ['if', ['>', n, 0], [call, "rt_ffi_ptr_add_raw", p, n]],
                        [
                            tailcall,
                            "rt_w1d_u64_to_val",
                            [call, "rt_w1d_xxh64_core", ['i64->ptr', p], n, k, -7046029288634856825, -4417276706812531889]
                        ]
                    ]
                ]
            ],
            [
                routine,
                "rt_ffi_find_byte",
                [[pv, val], [sv, val], [ev, val], [bv, val]],
                '->',
                [val],
                [attrs, noguard],
                '__sb__',
                [
                    impl,
                    [wasm32, [tailcall, "rt_ffi_find_byte_slow", pv, sv, ev, bv]],
                    [
                        portable,
                        [
                            'let',
                            [
                                [wp, i64, ['val->i64', pv]],
                                [ws, i64, ['val->i64', sv]],
                                [we, i64, ['val->i64', ev]],
                                [wb, i64, ['val->i64', bv]]
                            ],
                            [
                                'if',
                                [
                                    'and',
                                    ['==', ['and', ['or', ['or', wp, ws], ['or', we, wb]], 7], 0],
                                    ['>', wp, 0],
                                    ['>=', ws, 0],
                                    ['>=', we, ws],
                                    ['u<=', we, 2147483648],
                                    ['u<=', wb, 2040]
                                ],
                                [
                                    'let',
                                    [[lo, i64, [shr, ws, 3]], [hi, i64, [shr, we, 3]]],
                                    ['if', ['==', lo, hi], [ret, ['fix-word', -8]]],
                                    [tailcall, "rt_w1d_find_byte_short", ['i64->ptr', [shr, wp, 3]], lo, hi, [shr, wb, 3]]
                                ]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_ffi_find_byte_slow", pv, sv, ev, bv]
            ],
            [
                routine,
                "rt_ffi_find_byte_slow",
                [[pv, val], [sv, val], [ev, val], [bv, val]],
                '->',
                [val],
                [attrs, noguard],
                [
                    'let*',
                    [
                        [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                        [lo, i64, [call, "rt_ffi_val_to_i64", sv]],
                        [hi, i64, [call, "rt_ffi_val_to_i64", ev]],
                        [bi, i64, [call, "rt_ffi_val_to_i64", bv]]
                    ],
                    ['if', ['==', p, 0], '__nul__'],
                    ['if', ['or', ['or', ['<', lo, 0], ['<', hi, lo]], ['u>', hi, 268435456]], '__oob__'],
                    ['if', ['or', ['<', bi, 0], ['>', bi, 255]], '__ovf__'],
                    ['if', ['>', hi, 0], [call, "rt_ffi_ptr_add_raw", p, hi]],
                    ['if', ['==', lo, hi], [ret, ['fix-word', -8]]],
                    [tailcall, "rt_w1d_find_byte_short", ['i64->ptr', p], lo, hi, bi]
                ]
            ]
        ]
    ).

%% Build shared + FBIP unique `into!` read routines for a packed vector (`0 <= n <= len(dst)`).
% local
xa_air_rt_pal_ffi_vec_into_pair(Nm, FbipNm, Sub, Sh, MaxN, MaxWn, ErrFn) ->
    xa_air_rt_pal_ffi_expand(xa_air_rt_pal_ffi_sub(
        [
            [
                routine,
                '__nm__',
                [[dstv, val], [pv, val], [nv, val]],
                '->',
                [val],
                [attrs, noguard],
                '__sb__',
                [
                    'let',
                    [[wd, i64, ['val->i64', dstv]]],
                    ['if', ['!=', ['and', wd, 7], 5], [tailcall, '__err__', wd]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wd, 5]], 0], 248], '__sub__'],
                        [tailcall, '__err__', wd]
                    ],
                    [
                        'let*',
                        [
                            [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                            [n, i64, [call, "rt_ffi_val_to_i64", nv]],
                            [dlen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', dstv], 5]], 8]]
                        ],
                        ['if', ['==', p, 0], '__nul__'],
                        ['if', ['or', ['<', n, 0], ['u>', n, dlen], ['u>', n, '__max__']], '__oob__'],
                        [
                            'let',
                            [[nb, i64, [shl, n, '__sh__']], [db, i64, [shl, dlen, '__sh__']]],
                            ['if', ['>', nb, 0], [call, "rt_ffi_ptr_add_raw", p, nb]],
                            [
                                'let*',
                                [
                                    [totb, i64, ['and', ['+', db, 23], -8]],
                                    [raw, i64, [call, "rt_alloc", totb]],
                                    [pp, ptr, ['i64->ptr', raw]]
                                ],
                                [store, i64, pp, 0, ['or', [shl, totb, 8], '__sub__']],
                                [store, i64, pp, 8, dlen],
                                ['if', ['>', db, 0], [store, i64, pp, ['-', totb, 8], 0]],
                                [
                                    'if',
                                    ['>', nb, 0],
                                    [
                                        impl,
                                        [aarch64, [call, "rt_ffi_memcpy_raw", ['+', raw, 16], p, nb]],
                                        [portable, [memcpy, ['i64->ptr', ['+', raw, 16]], ['i64->ptr', p], nb]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['<', nb, db],
                                    [
                                        'let',
                                        [[ov1, i64, ['-', ['val->i64', dstv], 5]]],
                                        [
                                            memcpy,
                                            ['i64->ptr', ['+', ['+', raw, 16], nb]],
                                            ['i64->ptr', ['+', ['+', ov1, 16], nb]],
                                            ['-', db, nb]
                                        ]
                                    ]
                                ],
                                [ret, ['i64->val', ['or', raw, 5]]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                routine,
                '__fbip__',
                [[dstv, val], [pv, val], [nv, val]],
                '->',
                [val],
                [attrs, noguard],
                '__sb__',
                [
                    'let',
                    [[wd, i64, ['val->i64', dstv]]],
                    ['if', ['!=', ['and', wd, 7], 5], [tailcall, '__err__', wd]],
                    [
                        'let*',
                        [[ov, i64, ['-', wd, 5]], [hdr, i64, [load, i64, ['i64->ptr', ov], 0]]],
                        ['if', ['!=', ['and', hdr, 248], '__sub__'], [tailcall, '__err__', wd]],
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
                                [tailcall, '__nm__', dstv, pv, nv]
                            ]
                        ],
                        [
                            impl,
                            [wasm32, [progn]],
                            [
                                portable,
                                [
                                    'let',
                                    [[wp, i64, ['val->i64', pv]], [wn, i64, ['val->i64', nv]]],
                                    [
                                        'if',
                                        ['and', ['==', ['and', ['or', wp, wn], 7], 0], ['>', wp, 0], ['u<=', wn, '__maxw__']],
                                        [
                                            'let',
                                            [[n, i64, [shr, wn, 3]], [dlen, i64, [load, i64, ['i64->ptr', ov], 8]]],
                                            [
                                                'if',
                                                ['u<=', n, dlen],
                                                [
                                                    'let',
                                                    [[nb, i64, [shl, n, '__sh__']]],
                                                    [
                                                        'if',
                                                        ['>', nb, 0],
                                                        [
                                                            impl,
                                                            [aarch64, [call, "rt_ffi_memcpy_raw", ['+', ov, 16], [shr, wp, 3], nb]],
                                                            [portable, [memcpy, ['i64->ptr', ['+', ov, 16]], ['i64->ptr', [shr, wp, 3]], nb]]
                                                        ]
                                                    ],
                                                    [ret, dstv]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                                [n, i64, [call, "rt_ffi_val_to_i64", nv]],
                                [dlen, i64, [load, i64, ['i64->ptr', ov], 8]]
                            ],
                            ['if', ['==', p, 0], '__nul__'],
                            ['if', ['or', ['<', n, 0], ['u>', n, dlen], ['u>', n, '__max__']], '__oob__'],
                            [
                                'let',
                                [[nb, i64, [shl, n, '__sh__']]],
                                [
                                    'if',
                                    ['>', nb, 0],
                                    [
                                        progn,
                                        [call, "rt_ffi_ptr_add_raw", p, nb],
                                        [
                                            impl,
                                            [aarch64, [call, "rt_ffi_memcpy_raw", ['+', ov, 16], p, nb]],
                                            [portable, [memcpy, ['i64->ptr', ['+', ov, 16]], ['i64->ptr', p], nb]]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, dstv]
                        ]
                    ]
                ]
            ]
        ],
        [
            al_cons('__nm__', Nm),
            al_cons('__fbip__', FbipNm),
            al_cons('__sub__', Sub),
            al_cons('__sh__', Sh),
            al_cons('__max__', MaxN),
            al_cons('__maxw__', MaxWn),
            al_cons('__err__', ErrFn)
        ]
    )).

%% Zero-copy FBIP `into!` and batch `i32-vec` FFI read/write routines.
% local
xa_air_rt_pal_ffi_buf_vecs() ->
    xa_air_rt_pal_concat([xa_air_rt_pal_ffi_vec_into_pair(
        "rt_ffi_read_bytes_into",
        "rt_fbip_ffi_read_bytes_into",
        248,
        0,
        268435456,
        2147483648,
        "rt_w1d_err_not_u8v_val"
    ), xa_air_rt_pal_ffi_vec_into_pair(
        "rt_ffi_read_i32_vec_into",
        "rt_fbip_ffi_read_i32_vec_into",
        184,
        2,
        67108864,
        536870912,
        "rt_w1d_err_not_i32v_val"
    ), xa_air_rt_pal_ffi_expand([
        [
            routine,
            "rt_ffi_read_i32_vec",
            [[pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            '__sb__',
            [
                impl,
                [wasm32, [tailcall, "rt_ffi_read_i32_vec_slow", pv, nv]],
                [
                    portable,
                    [
                        'let',
                        [[wp, i64, ['val->i64', pv]], [wn, i64, ['val->i64', nv]]],
                        [
                            'if',
                            ['and', ['==', ['and', ['or', wp, wn], 7], 0], ['>', wp, 0], ['u<=', wn, 536870912]],
                            [
                                'let*',
                                [
                                    [p, i64, [shr, wp, 3]],
                                    [n, i64, [shr, wn, 3]],
                                    [nb, i64, [shl, n, 2]],
                                    [totb, i64, ['and', ['+', nb, 23], -8]],
                                    [cur, i64, ['hp-get']],
                                    [nxt, i64, ['+', cur, totb]]
                                ],
                                [
                                    'if',
                                    ['and', ['u>=', nxt, cur], ['u<=', nxt, ['hl-get']]],
                                    [
                                        progn,
                                        ['hp-set', nxt],
                                        [
                                            'let',
                                            [[pp, ptr, ['i64->ptr', cur]]],
                                            [store, i64, pp, 0, ['or', [shl, totb, 8], 184]],
                                            [store, i64, pp, 8, n],
                                            [
                                                'if',
                                                ['>', nb, 0],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', nxt], -8, 0],
                                                    [
                                                        impl,
                                                        [
                                                            'x86-64',
                                                            [
                                                                'if',
                                                                ['u<=', nb, 64],
                                                                [tailcall, "rt_w1f_u8_copy_short", ['i64->val', ['or', cur, 5]], ['+', cur, 16], p, nb],
                                                                [
                                                                    'if',
                                                                    ['u<=', nb, 2048],
                                                                    [tailcall, "rt_w1f_u8_copy_avx_ret", ['i64->val', ['or', cur, 5]], ['+', cur, 16], p, nb],
                                                                    [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', p], nb]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            aarch64,
                                                            [
                                                                'if',
                                                                ['u<=', nb, 64],
                                                                [tailcall, "rt_w1f_u8_copy_short", ['i64->val', ['or', cur, 5]], ['+', cur, 16], p, nb],
                                                                [tailcall, "rt_w1f_u8_copy_avx_ret", ['i64->val', ['or', cur, 5]], ['+', cur, 16], p, nb]
                                                            ]
                                                        ],
                                                        [portable, [memcpy, ['i64->ptr', ['+', cur, 16]], ['i64->ptr', p], nb]]
                                                    ]
                                                ]
                                            ],
                                            [ret, ['i64->val', ['or', cur, 5]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_ffi_read_i32_vec_slow", pv, nv]
        ],
        [
            routine,
            "rt_ffi_read_i32_vec_slow",
            [[pv, val], [nv, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[p, i64, [call, "rt_ffi_val_to_u64", pv]], [n, i64, [call, "rt_ffi_val_to_i64", nv]]],
                ['if', ['==', p, 0], '__nul__'],
                ['if', ['or', ['<', n, 0], ['u>', n, 67108864]], '__oob__'],
                [
                    'let',
                    [[nb, i64, [shl, n, 2]]],
                    ['if', ['>', nb, 0], [call, "rt_ffi_ptr_add_raw", p, nb]],
                    [
                        'let*',
                        [
                            [totb, i64, ['and', ['+', nb, 23], -8]],
                            [raw, i64, [call, "rt_alloc", totb]],
                            [pp, ptr, ['i64->ptr', raw]]
                        ],
                        [store, i64, pp, 0, ['or', [shl, totb, 8], 184]],
                        [store, i64, pp, 8, n],
                        [
                            'if',
                            ['>', nb, 0],
                            [
                                progn,
                                [store, i64, pp, ['-', totb, 8], 0],
                                [
                                    impl,
                                    [aarch64, [call, "rt_ffi_memcpy_raw", ['+', raw, 16], p, nb]],
                                    [portable, [memcpy, ['i64->ptr', ['+', raw, 16]], ['i64->ptr', p], nb]]
                                ]
                            ]
                        ],
                        [ret, ['i64->val', ['or', raw, 5]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_ffi_write_i32_vec",
            [[pv, val], [capv, val], [v, val]],
            '->',
            [val],
            [attrs, noguard],
            '__sb__',
            [
                impl,
                [wasm32, [tailcall, "rt_ffi_write_i32_vec_slow", pv, capv, v]],
                [
                    portable,
                    [
                        'let',
                        [[wp, i64, ['val->i64', pv]], [wc, i64, ['val->i64', capv]], [wv, i64, ['val->i64', v]]],
                        [
                            'if',
                            [
                                'and',
                                ['==', ['and', ['or', wp, wc], 7], 0],
                                ['>', wp, 0],
                                ['u<=', wc, 536870912],
                                ['==', ['and', wv, 7], 5]
                            ],
                            [
                                'let*',
                                [[ov, i64, ['-', wv, 5]], [hdr, i64, [load, i64, ['i64->ptr', ov], 0]]],
                                [
                                    'if',
                                    ['==', ['and', hdr, 248], 184],
                                    [
                                        'let',
                                        [[n, i64, [load, i64, ['i64->ptr', ov], 8]]],
                                        [
                                            'if',
                                            ['u<=', n, [shr, wc, 3]],
                                            [
                                                'let',
                                                [[nb, i64, [shl, n, 2]]],
                                                [
                                                    'if',
                                                    ['>', nb, 0],
                                                    [
                                                        impl,
                                                        [aarch64, [call, "rt_ffi_memcpy_raw", [shr, wp, 3], ['+', ov, 16], nb]],
                                                        [portable, [memcpy, ['i64->ptr', [shr, wp, 3]], ['i64->ptr', ['+', ov, 16]], nb]]
                                                    ]
                                                ],
                                                [ret, ['fix-word', [shl, n, 3]]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_ffi_write_i32_vec_slow", pv, capv, v]
        ],
        [
            routine,
            "rt_ffi_write_i32_vec_slow",
            [[pv, val], [capv, val], [v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [p, i64, [call, "rt_ffi_val_to_u64", pv]],
                    [cap, i64, [call, "rt_ffi_val_to_i64", capv]],
                    [w, i64, ['val->i64', v]]
                ],
                ['if', ['==', p, 0], '__nul__'],
                ['if', ['!=', ['and', w, 7], 5], [tailcall, "rt_w1d_err_not_i32v_val", w]],
                [
                    'let*',
                    [[ov, i64, ['-', w, 5]], [hdr, i64, [load, i64, ['i64->ptr', ov], 0]]],
                    ['if', ['!=', ['and', hdr, 248], 184], [tailcall, "rt_w1d_err_not_i32v_val", w]],
                    [
                        'let',
                        [[n, i64, [load, i64, ['i64->ptr', ov], 8]]],
                        ['if', ['or', ['<', cap, 0], ['u>', n, cap], ['u>', n, 67108864]], '__oob__'],
                        [
                            'let',
                            [[nb, i64, [shl, n, 2]]],
                            [
                                'if',
                                ['>', nb, 0],
                                [
                                    progn,
                                    [call, "rt_ffi_ptr_add_raw", p, nb],
                                    [
                                        impl,
                                        [aarch64, [call, "rt_ffi_memcpy_raw", p, ['+', ov, 16], nb]],
                                        [portable, [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', ov, 16]], nb]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, ['fix-word', [shl, n, 3]]]
                    ]
                ]
            ]
        ]
    ])]).

%% Return OS/PAL syscall-bridge, threading, and --lib lifecycle routines (eagerly expanded, excluding foreign-memory
%% FFI/mut-bytes helpers whose AIR references core/w1d data and routines).
xa_air_rt_pal_sys_routines() ->
    xa_air_rt_pal_concat(
        [
            xa_air_rt_w1n_expand_list(xa_air_rt_pal_vdso_resolver(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_w1n_expand_list(xa_air_rt_pal_vdso_clock(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_pal_core_routines(),
            xa_air_rt_pal_fs_routines(),
            xa_air_rt_pal_sync_net_routines(),
            xa_air_rt_pal_compat_routines(),
            xa_air_rt_pal_darwin_reuse_routines(),
            xa_air_rt_w1n_expand_list(xa_air_rt_pal_lib_trim_routines(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_w1n_expand_list(xa_air_rt_pal_lib_exit_trim_routines(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_w1n_expand_list(xa_air_rt_pal_lib_fast_routines(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_pal_lib_routines()
        ]
    ).

%% Return the complete list of Alien-S v2 PAL, FFI, and --lib lifecycle runtime routines (eagerly expanded).
xa_air_rt_pal_routines() ->
    xa_air_rt_pal_concat(
        [
            xa_air_rt_w1n_expand_list(xa_air_rt_pal_vdso_resolver(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_w1n_expand_list(xa_air_rt_pal_vdso_clock(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_pal_core_routines(),
            xa_air_rt_pal_fs_routines(),
            xa_air_rt_pal_sync_net_routines(),
            xa_air_rt_pal_compat_routines(),
            xa_air_rt_pal_ffi_routines(),
            xa_air_rt_pal_ffi_scan_routines(),
            xa_air_rt_pal_ffi_buf_scan(),
            xa_air_rt_pal_ffi_buf_vecs(),
            xa_air_rt_pal_mut_bytes_core(),
            xa_air_rt_pal_mut_bytes_write(),
            xa_air_rt_pal_darwin_reuse_routines(),
            xa_air_rt_w1n_expand_list(xa_air_rt_pal_lib_trim_routines(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_w1n_expand_list(xa_air_rt_pal_lib_exit_trim_routines(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_w1n_expand_list(xa_air_rt_pal_lib_fast_routines(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_pal_lib_routines()
        ]
    ).

%% Lazy PAL runtime routine aggregator keeping compacted PAL and --lib bodies unexpanded until reachable.
xa_air_rt_pal_routines_lazy() ->
    xa_air_rt_pal_concat(
        [
            xa_air_rt_w1n_lazy_list(xa_air_rt_pal_vdso_resolver(), w2p, nil, nil),
            xa_air_rt_w1n_lazy_list(xa_air_rt_pal_vdso_clock(), w2p, nil, nil),
            xa_air_rt_w1n_lazy_list(xa_air_rt_pal_core_raw(), w2p, nil, nil),
            xa_air_rt_pal_fs_routines_lazy(),
            xa_air_rt_w1n_lazy_list(xa_air_rt_pal_sync_net_raw(), w2p, nil, nil),
            xa_air_rt_w1n_lazy_list(xa_air_rt_pal_compat_raw(), w2p, nil, nil),
            xa_air_rt_pal_ffi_routines_lazy(),
            xa_air_rt_pal_ffi_scan_routines_lazy(),
            xa_air_rt_pal_ffi_buf_scan(),
            xa_air_rt_pal_ffi_buf_vecs(),
            xa_air_rt_pal_mut_bytes_core(),
            xa_air_rt_pal_mut_bytes_write(),
            xa_air_rt_pal_darwin_reuse_routines(),
            xa_air_rt_w1n_lazy_list(xa_air_rt_pal_lib_trim_routines(), w2p, nil, nil),
            xa_air_rt_w1n_lazy_list(xa_air_rt_pal_lib_exit_trim_routines(), w2p, nil, nil),
            xa_air_rt_w1n_lazy_list(xa_air_rt_pal_lib_fast_routines(), w2p, nil, nil),
            xa_air_rt_pal_lib_routines_lazy()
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

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

