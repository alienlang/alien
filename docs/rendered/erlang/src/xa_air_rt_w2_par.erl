% [Alien pure view (erlang) | 53 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w2p_append/2, xa_air_rt_w2p_concat_rev/2, xa_air_rt_w2p_concat/1, xa_air_rt_w2p_lc256_rev/2, xa_air_rt_w2p_mask8_entry_rev/3, xa_air_rt_w2p_mask8_rev/2, xa_air_rt_w2p_data/0, xa_air_rt_w2p_lc_binds/3, xa_air_rt_w2p_cls_binds/3, xa_air_rt_w2p_sym_probe_opt/3, xa_air_rt_w2p_sym_probe/2, xa_air_rt_w2p_up_binds/3, xa_air_rt_w2p_cls_miss/4, xa_air_rt_w2p_sym_lookup_short/6, xa_air_rt_w2p_sym_lookup/5, xa_air_rt_w2p_sym_match/2, xa_air_rt_w2p_intern_short_classes/3, xa_air_rt_w2p_intern_ptr_routine/1, xa_air_rt_w2p_intern_str_short_routine/0, xa_air_rt_w2p_srsym_routine/0, xa_air_rt_w2p_intern_long_routine/1, xa_air_rt_w2p_sym_hash_tail/0, xa_air_rt_w2p_sym_hash_let/2, xa_air_rt_w2p_sym_hash_routine/0, xa_air_rt_w2p_intern_xlong_core_routine/0, xa_air_rt_w2p_raw_miss_routines/0, xa_air_rt_w2p_intern_xlong_routine/0, xa_air_rt_w2p_intern_xlong_fold_routine/0, xa_air_rt_w2p_sym_tail_routines/0, xa_air_rt_w2p_sym_routines/0, xa_air_rt_w2p_actor_routines/0, xa_air_rt_w2p_sym_sweep_routines/0, xa_air_rt_w2p_routines/0, xa_air_rt_w2p_routines_lazy/0]).

%% Stage-0 tail-recursive list append preserving element order without stack growth.
xa_air_rt_w2p_append(Xs, Ys) ->
    xa_obj_wasm_bs(lists:reverse(Xs), Ys).

%% Tail-recursively folds a list of routine groups into a single reversed accumulator.
xa_air_rt_w2p_concat_rev(Groups, Acc) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> Acc;
        false -> xa_air_rt_w2p_concat_rev(al_cdr(Groups), xa_obj_wasm_bs(al_car(Groups), Acc))
    end.

%% Flattens Wave 2 Parallel routine-group lists in declaration order.
xa_air_rt_w2p_concat(Groups) ->
    lists:reverse(xa_air_rt_w2p_concat_rev(Groups, nil)).

%% Builds the 256-byte ASCII lowercase map rt_intern_buf_ptr folds 1..4-byte names through (A-Z -> a-z, every
%% other byte unchanged, matching rt_w2p_copy_lower) in reverse countdown order.
xa_air_rt_w2p_lc256_rev(I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false ->
            xa_air_rt_w2p_lc256_rev(
                (I - 1),
                al_cons(case ((I < 65) orelse (I > 90)) of
                    true -> I;
                    false -> (I + 32)
                end, Acc)
            )
    end.

%% Appends 8 little-endian mask bytes for one entry of rt_d_w2p_mask8 (low k bytes 255, high 8-k bytes 0).
xa_air_rt_w2p_mask8_entry_rev(K, B, Acc) ->
    case (B < 0) of
        true -> Acc;
        false ->
            xa_air_rt_w2p_mask8_entry_rev(
                K,
                (B - 1),
                al_cons(case (B < K) of
                    true -> 255;
                    false -> 0
                end, Acc)
            )
    end.

%% Builds the 64-byte little-endian u64 mask table rt_d_w2p_mask8[0..7] = (1 << (8*k)) - 1 for branchless 1..7B loads.
xa_air_rt_w2p_mask8_rev(K, Acc) ->
    case (K < 0) of
        true -> Acc;
        false -> xa_air_rt_w2p_mask8_rev((K - 1), xa_air_rt_w2p_mask8_entry_rev(K, 7, Acc))
    end.

%% Public export returning Wave 2 Parallel static (data ...) forms: actor/future/network errors,
%% monitor/result symbols, ALNODE02 handshake tags, /proc or /sys paths, and the symbol-interning lowercase/mask maps.
xa_air_rt_w2p_data() ->
    [[data, "rt_d_w2p_lc256", "raw", xa_air_rt_w2p_lc256_rev(255, nil)] | al_cons([data, "rt_d_w2p_mask8", "raw", xa_air_rt_w2p_mask8_rev(7, nil)], [
    [data, "rt_d_w2p_msg_not_pid", "string", "Expected pid\n"],
    [data, "rt_d_w2p_msg_pid_rng", "string", "make-pid expects node and local ids in 0..4294967295\n"],
    [data, "rt_d_w2p_msg_not_fut", "string", "Expected future\n"],
    [data, "rt_d_w2p_msg_msg_err", "string", "Message encoding/decoding error"],
    [data, "rt_d_w2p_msg_unser", "string", "Unserializable message value\n"],
    [data, "rt_d_w2p_msg_clone_err", "string", "Thread spawn/pool error"],
    [data, "rt_d_w2p_msg_jit_spawn", "string", "spawn is not allowed inside xa-jit-call"],
    [data, "rt_d_w2p_spawn_list", "string", "spawn: expected proper list, got "],
    [data, "rt_d_w2p_msg_net_err", "string", "Actor network error"],
    [data, "rt_d_w2p_msg_sb_fut", "string", "Cannot force pending future inside sandbox"],
    [
        data,
        "rt_d_w2p_msg_cookie",
        "string",
        "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_bind",
        "string",
        "ALIEN_NODE_BIND must be a dotted-quad IPv4 address (node-listen binds 127.0.0.1 by default)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_nc_cap",
        "string",
        "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"
    ],
    [
        data,
        "rt_d_w2p_msg_nc_to",
        "string",
        "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_nc_sh",
        "string",
        "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_nc_rst",
        "string",
        "node-connect: network error while reading the listener's handshake greeting (connection reset)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_auth",
        "string",
        "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, not an Alien node, or handshake timeout)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_id0",
        "string",
        "node-listen/node-connect: node ids 0 (the local alias of pids minted before node-listen) and 4294967295 (unroutable remote pids) are reserved; use 1..4294967294\n"
    ],
    [
        data,
        "rt_d_w2p_msg_xfer_big",
        "string",
        "Task value too large to transfer between threads (over 512 MiB)\n"
    ],
    [
        data,
        "rt_d_w2p_msg_xfer_cell",
        "string",
        "Task value holds a mutable cell and cannot be transferred between threads\n"
    ],
    [data, "rt_d_w2p_msg_xfer_bad", "string", "Task value has a corrupt object header\n"],
    [data, "rt_d_w2p_eb_escape", "string", "ext-bytes: cannot escape thread-local host-mapped view\n"],
    [data, "rt_d_w2p_msg_intern_heap", "string", "rt_intern_buf: on-heap buffer > 512 bytes"],
    [data, "rt_d_w2p_sym_ok", "string", "ok"],
    [data, "rt_d_w2p_sym_err", "string", "err"],
    [data, "rt_d_w2p_sym_down", "string", "down"],
    [data, "rt_d_w2p_sym_normal", "string", "normal"],
    [data, "rt_d_w2p_sym_error", "string", "error"],
    [data, "rt_d_w2p_sym_noproc", "string", "noproc"],
    [data, "rt_d_w2p_nsec_magic", "raw", [65, 76, 78, 79, 68, 69, 48, 50]],
    [data, "rt_d_w2p_nsec_lbl_c", "raw", [65, 76, 78, 79, 68, 69, 45, 67]],
    [data, "rt_d_w2p_nsec_lbl_s", "raw", [65, 76, 78, 79, 68, 69, 45, 83]],
    [data, "rt_d_w2p_env_cookie", "raw", "ALIEN_NODE_COOKIE="],
    [data, "rt_d_w2p_env_bind", "raw", "ALIEN_NODE_BIND="],
    [data, "rt_d_w2p_env_max_workers", "raw", "ALIEN_POOL_MAX_WORKERS="],
    [data, "rt_d_w2p_thread_status", "raw", "/proc/thread-self/status"],
    [data, "rt_d_w2p_cpu_online", "raw", "/sys/devices/system/cpu/online"],
    [data, "rt_d_w2p_proc_task", "raw", "/proc/self/task/"],
    [data, "rt_d_w2p_localhost", "raw", "localhost"]
])].

%% Alien-S let* bindings for t = w & 0x7f.. and out = the i64 variable w with every ASCII A-Z byte lane folded to
%% a-z: the lane test ((t + 0x3f..) ^ (t + 0x25..)) & ~(w | 0x7f..) is branch-free and exact for all 256 byte
%% values (lanes >= 0x80 never fold), matching rt_w2p_copy_lower and rt_d_w2p_lc256.
xa_air_rt_w2p_lc_binds(W, Tv, Out) ->
    [
        [Tv, i64, ['and', W, 9187201950435737471]],
        [
            Out,
            i64,
            [
                'or',
                W,
                [
                    shr,
                    [
                        'and',
                        ['xor', ['+', Tv, 4557430888798830399], ['+', Tv, 2676586395008836901]],
                        ['xor', ['or', W, 9187201950435737471], -1]
                    ],
                    2
                ]
            ]
        ]
    ].

%% Alien-S let* bindings of the 2..4-byte class word lw: without fold, raw little-endian bytes (using a masked i32
%% load for k=3 when str-safe guarantees an Alien string with NUL terminator); with fold, SWAR-lowercased in place.
xa_air_rt_w2p_cls_binds(Fold, StrSafe, K) ->
    RawExpr = case (K == 2) of
        true -> [zext, i64, [load, i16, bp, 0]];
        false -> case (K == 3) of
            true -> case al_truthy(StrSafe) of
                true -> ['and', [zext, i64, [load, i32, bp, 0]], 16777215];
                false -> ['or', [zext, i64, [load, i16, bp, 0]], [shl, [zext, i64, [load, i8, bp, 2]], 16]]
            end;
            false -> [zext, i64, [load, i32, bp, 0]]
        end
    end,
    case al_truthy(Fold) of
        true -> al_cons([w, i64, RawExpr], xa_air_rt_w2p_lc_binds(w, t1, lw));
        false -> [[lw, i64, RawExpr]]
    end.

%% Alien-S statements probing the symbol table with hash h bound by the enclosing let*: load the bucket head (plain
%% indexed load on x86-64, whose loads already have acquire order; load-acq elsewhere), filter each node by its
%% inline 64-bit hash [cur+16] == h before chasing nvp = [cur+8] (eliminating name-string cache misses on collisions).
%% When `peel` is non-nil (hot raw paths), peel the head node so first-hit lookups fall straight through.
xa_air_rt_w2p_sym_probe_opt(Peel, Match, Miss) ->
    Probe = [
        'if',
        ['==', [load, i64, ['i64->ptr', cur], 16], h],
        [
            'let',
            [[nvp, ptr, ['i64->ptr', [load, i64, ['i64->ptr', cur], 8]]]],
            ['if', Match, [ret, ['i64->val', ['+', cur, 3]]]]
        ]
    ],
    Next = ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 24]],
    [
        [
            impl,
            [
                'x86-64',
                [
                    'set!',
                    cur,
                    [
                        loadx,
                        i64,
                        ['i64->ptr', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                        ['and', h, 16383],
                        8,
                        0
                    ]
                ]
            ],
            [
                portable,
                [
                    'set!',
                    cur,
                    [
                        'load-acq',
                        i64,
                        [
                            'i64->ptr',
                            ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, ['and', h, 16383], 3]]
                        ],
                        0
                    ]
                ]
            ]
        ],
        case al_truthy(Peel) of
            true -> ['if', ['!=', cur, 0], [progn, Probe, Next, [while, ['!=', cur, 0], Probe, Next]]];
            false -> [while, ['!=', cur, 0], Probe, Next]
        end,
        Miss
    ].

%% Default hot symbol-table probe with peeled head node.
xa_air_rt_w2p_sym_probe(Match, Miss) ->
    xa_air_rt_w2p_sym_probe_opt(true, Match, Miss).

%% Alien-S let* bindings computing `out` = non-zero iff any byte lane of qword `w` is an ASCII uppercase letter A-Z.
xa_air_rt_w2p_up_binds(W, Tv, Out) ->
    [
        [Tv, i64, ['and', W, 9187201950435737471]],
        [
            Out,
            i64,
            [
                'and',
                ['xor', ['+', Tv, 4557430888798830399], ['+', Tv, 2676586395008836901]],
                ['xor', ['or', W, 9187201950435737471], -1]
            ]
        ]
    ].

%% Miss statement of a class lookup: case-folding lookups insert directly through rt_intern_buf_miss; raw lookups
%% tailcall compact cold helpers (rt_w2p_short_miss / rt_w2p_long_miss) that check ASCII A-Z once instead of
%% duplicating SWAR uppercase checks into every length arm, keeping hot lookup routines compact for I-cache and ELF diet.
xa_air_rt_w2p_cls_miss(Fold, Nlen, Twin, UpKind) ->
    Ins = [tailcall, "rt_intern_buf_miss", ['ptr->i64', bp], Nlen, ['and', h, 16383], h],
    Retry = [tailcall, Twin, ['ptr->i64', bp], n],
    case al_truthy(Fold) of
        true -> Ins;
        false -> case (UpKind =:= byte) of
            true -> ['if', ['u<', ['-', lw, 65], 26], Retry, Ins];
            false -> case (UpKind =:= w1) of
                true -> [tailcall, "rt_w2p_short_miss", ['ptr->i64', bp], Nlen, lw, h];
                false -> case (UpKind =:= w2) of
                    true -> [tailcall, "rt_w2p_long_miss", ['ptr->i64', bp], n, lw, b, h];
                    false -> Retry
                end
            end
        end
    end.

%% One 1-imul keyed bijective lookup for 0..4B classes (where input fits in 32 bits and multiplier y is independent
%% of input bytes, so m = (x_expr ^ seed) * (y_expr | 1), h = m ^ (m >> 32) achieves full SAC avalanche across all
%% bucket/HAMT bits without 128-bit mul/umulh), then probes the bucket for `match` or runs `miss`.
xa_air_rt_w2p_sym_lookup_short(Peel, Binds, XExpr, YExpr, Match, Miss) ->
    ['let*' | al_cons(xa_air_rt_w2p_append(
    Binds,
    [
        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
        [hm, i64, ['*', ['xor', XExpr, seed], ['or', YExpr, 1]]],
        [h, i64, ['xor', hm, [shr, hm, 32]]],
        [cur, i64, 0]
    ]
), xa_air_rt_w2p_sym_probe_opt(Peel, Match, Miss))].

%% One 128-bit wymix lookup for 5..16B names (64-bit packed inputs needing full 128-bit product mixing):
%% m = wymix(lw ^ seed, y), h = m ^ (m >> 32), then probes the bucket for `match` or runs `miss`.
xa_air_rt_w2p_sym_lookup(Peel, Binds, Y, Match, Miss) ->
    ['let*' | al_cons(xa_air_rt_w2p_append(
    Binds,
    [
        [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
        [x, i64, ['xor', lw, seed]],
        [y, i64, Y],
        [hm, i64, ['xor', ['*', x, y], [umulh, x, y]]],
        [h, i64, ['xor', hm, [shr, hm, 32]]],
        [cur, i64, 0]
    ]
), xa_air_rt_w2p_sym_probe_opt(Peel, Match, Miss))].

%% Match test of the 1..4-byte classes: the stored name has length nlen and its word `sword` equals lw.
xa_air_rt_w2p_sym_match(Nlen, Sword) ->
    ['and', ['==', [load, i64, nvp, 6], Nlen], ['==', Sword, lw]].

%% Alien-S dispatch over length classes 0..7 for bp and n < 8 (when long-opt is non-nil, n >= 8 branches to long-opt).
%% 0..4B hashes lw with 1-imul keyed mix; 5..7B packs the overlapping u32 halves into 64-bit lw and hashes with
%% 128-bit wymix(lw ^ seed, seed + K + n) for unbiased SAC across all bits; fold=t SWAR-lowercases first.
xa_air_rt_w2p_intern_short_classes(Fold, StrSafe, LongOpt) ->
    Peel = case (not al_truthy(Fold)) of true -> StrSafe; false -> nil end,
    Cls47 = [
        'if',
        ['==', n, 4],
        xa_air_rt_w2p_sym_lookup_short(
            Peel,
            xa_air_rt_w2p_cls_binds(Fold, StrSafe, 4),
            lw,
            ['+', seed, 2135587865],
            xa_air_rt_w2p_sym_match(4, [zext, i64, [load, i32, nvp, 14]]),
            xa_air_rt_w2p_cls_miss(Fold, 4, "rt_w2p_intern_fold", w1)
        ),
        xa_air_rt_w2p_sym_lookup(
            Peel,
            case al_truthy(Fold) of
                true ->
                    al_cons([
                w0,
                i64,
                ['or', [zext, i64, [load, i32, bp, 0]], [shl, [zext, i64, [load, i32, ['ptr+', bp, n], -4]], 32]]
            ], xa_air_rt_w2p_lc_binds(w0, t1, lw));
                false ->
                    [
                        [
                            lw,
                            i64,
                            ['or', [zext, i64, [load, i32, bp, 0]], [shl, [zext, i64, [load, i32, ['ptr+', bp, n], -4]], 32]]
                        ]
                    ]
            end,
            ['+', ['+', seed, n], 2135587861],
            [
                'and',
                ['==', [load, i64, nvp, 6], n],
                [
                    '==',
                    ['or', [zext, i64, [load, i32, nvp, 14]], [shl, [zext, i64, [load, i32, ['ptr+', nvp, n], 10]], 32]],
                    lw
                ]
            ],
            xa_air_rt_w2p_cls_miss(Fold, n, "rt_w2p_intern_fold", w1)
        )
    ],
    [
        'if',
        ['u<', n, 4],
        [
            'if',
            ['==', n, 3],
            xa_air_rt_w2p_sym_lookup_short(
                Peel,
                xa_air_rt_w2p_cls_binds(Fold, StrSafe, 3),
                lw,
                ['+', seed, 2135587864],
                xa_air_rt_w2p_sym_match(3, [zext, i64, [load, i32, nvp, 14]]),
                xa_air_rt_w2p_cls_miss(Fold, 3, "rt_w2p_intern_fold", w1)
            ),
            [
                'if',
                ['==', n, 2],
                xa_air_rt_w2p_sym_lookup_short(
                    Peel,
                    xa_air_rt_w2p_cls_binds(Fold, StrSafe, 2),
                    lw,
                    ['+', seed, 2135587863],
                    xa_air_rt_w2p_sym_match(2, ['and', [zext, i64, [load, i32, nvp, 14]], 65535]),
                    xa_air_rt_w2p_cls_miss(Fold, 2, "rt_w2p_intern_fold", w1)
                ),
                [
                    'if',
                    ['==', n, 0],
                    [tailcall, "rt_w2p_intern_empty", ['ptr->i64', bp]],
                    [
                        'let',
                        [
                            [
                                lw,
                                i64,
                                case al_truthy(Fold) of
                                    true ->
                                        [
                                            zext,
                                            i64,
                                            [
                                                loadx,
                                                i8,
                                                ['i64->ptr', ['val->i64', [data, "rt_d_w2p_lc256"]]],
                                                [zext, i64, [load, i8, bp, 0]],
                                                1,
                                                0
                                            ]
                                        ];
                                    false -> [zext, i64, [load, i8, bp, 0]]
                                end
                            ]
                        ],
                        [
                            'if',
                            ['==', lw, 116],
                            [
                                'let',
                                [[tv, i64, ['val->i64', ['$alien:sym:true']]]],
                                ['if', ['and', ['!=', tv, 0], ['!=', tv, 7]], [ret, ['i64->val', tv]]]
                            ]
                        ],
                        xa_air_rt_w2p_sym_lookup_short(
                            Peel,
                            nil,
                            lw,
                            ['+', seed, 2135587862],
                            xa_air_rt_w2p_sym_match(1, [zext, i64, [load, i8, nvp, 14]]),
                            xa_air_rt_w2p_cls_miss(Fold, 1, "rt_w2p_intern_fold", byte)
                        )
                    ]
                ]
            ]
        ],
        case (LongOpt =:= nil orelse LongOpt =:= []) of
            true -> Cls47;
            false -> ['if', ['u>=', n, 8], LongOpt, Cls47]
        end
    ].

%% rt_w2p_intern_ptr_core (fold nil), the lock-free bucket-table lookup behind arbitrary-buffer interning, and its
%% case-folding twin rt_w2p_intern_fold (fold t): n >= 8 routes to rt_intern_buf_long / rt_w2p_intern_long_fold.
xa_air_rt_w2p_intern_ptr_routine(Fold) ->
    [
        routine,
        case al_truthy(Fold) of
            true -> "rt_w2p_intern_fold";
            false -> "rt_w2p_intern_ptr_core"
        end,
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[bp, ptr, ['i64->ptr', buf]]],
            xa_air_rt_w2p_intern_short_classes(
                Fold,
                nil,
                [
                    tailcall,
                    case al_truthy(Fold) of
                        true -> "rt_w2p_intern_long_fold";
                        false -> "rt_intern_buf_long"
                    end,
                    ['ptr->i64', bp],
                    n
                ]
            )
        ]
    ].

%% rt_w2p_intern_str_short: compact frameless 2-arg n < 8 bucket-table lookup for known Alien string buffers
%% (miss path of rt_str_range_to_sym); omits n >= 8 and uses a masked 32-bit load for n == 3.
xa_air_rt_w2p_intern_str_short_routine() ->
    [
        routine,
        "rt_w2p_intern_str_short",
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        ['let', [[bp, ptr, ['i64->ptr', buf]]], xa_air_rt_w2p_intern_short_classes(nil, true, nil)]
    ].

%% rt_str_range_to_sym, the fused (sym (slice s i j)) entry (overrides W1): frameless tag/bounds checks and
%% zero-taken-jump fall-through direct-mapped 1..7B cache hit (TC+81920, 1024x16B); 8..512B tailcalls
%% rt_intern_buf_long (probing C2 8..16B at TC+98304 and C3 17..32B at TC+106496).
xa_air_rt_w2p_srsym_routine() ->
    [
        routine,
        "rt_str_range_to_sym",
        [[s, val], [i, val], [j, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[p, i64, ['+', ['val->i64', s], 14]], [wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
            [
                'if',
                ['!=', ['and', ['or', p, ['or', wi, wj]], 7], 0],
                [tailcall, "rt_w2p_srsym_slow", ['i64->val', ['-', p, 14]], ['i64->val', wi], ['i64->val', wj]]
            ],
            [
                'let*',
                [[slen, i64, [load, i64, ['i64->ptr', p], -8]], [si, i64, [sar, wi, 3]], [sj, i64, [sar, wj, 3]]],
                [
                    'if',
                    ['or', ['u>', si, sj], ['u>', sj, slen]],
                    [tailcall, "rt_w2p_srsym_slow", ['i64->val', ['-', p, 14]], ['i64->val', wi], ['i64->val', wj]]
                ],
                [
                    'let*',
                    [[n, i64, ['-', sj, si]], [buf, i64, ['+', p, si]]],
                    [
                        'if',
                        ['u>=', ['-', n, 1], 7],
                        [
                            progn,
                            ['if', ['u<=', ['-', n, 8], 504], [tailcall, "rt_intern_buf_long", buf, n]],
                            ['if', ['==', n, 0], [tailcall, "rt_w2p_intern_empty", buf]],
                            [tailcall, "rt_w2p_srsym_slow", ['i64->val', ['-', p, 14]], ['i64->val', wi], ['i64->val', wj]]
                        ]
                    ],
                    ['if', ['u>', ['+', si, 8], slen], [tailcall, "rt_w2p_intern_str_short", buf, n]],
                    [
                        'let*',
                        [
                            [raw, i64, [load, i64, ['i64->ptr', buf], 0]],
                            [mask, i64, [loadx, i64, ['i64->ptr', ['val->i64', [data, "rt_d_w2p_mask8"]]], n, 8, 0]],
                            [key, i64, ['or', ['and', raw, mask], [shl, n, 56]]],
                            [off, i64, ['and', [shr, ['*', key, -7046029254386353131], 50], 16368]],
                            [tc, i64, ['tc-load', base]],
                            [ep, i64, ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1]]
                        ],
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 73712]], 0], ep],
                            [tailcall, "rt_w2p_sym_c1_miss", buf, n, key, off]
                        ],
                        [
                            'let',
                            [[ent, ptr, ['i64->ptr', ['+', ['+', tc, 81920], off]]]],
                            ['if', ['!=', [load, i64, ent, 0], key], [tailcall, "rt_w2p_sym_c1_miss", buf, n, key, off]],
                            [ret, [load, val, ent, 8]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% rt_w2p_intern_long_core (fold nil) and its case-folding twin rt_w2p_intern_long_fold (fold t), frameless 2-arg
%% 8..16-byte bucket-table lookups hashing lw = q[0], b = q[n-8] with [cur+16]==h filter and lowercase skip-fold.
xa_air_rt_w2p_intern_long_routine(Fold) ->
    [
        routine,
        case al_truthy(Fold) of
            true -> "rt_w2p_intern_long_fold";
            false -> "rt_w2p_intern_long_core"
        end,
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[bp, ptr, ['i64->ptr', buf]]],
            [
                'if',
                ['u>', n, 16],
                [
                    tailcall,
                    case al_truthy(Fold) of
                        true -> "rt_w2p_intern_xlong_fold";
                        false -> "rt_w2p_intern_xlong"
                    end,
                    ['ptr->i64', bp],
                    n
                ]
            ],
            xa_air_rt_w2p_sym_lookup(
                (not al_truthy(Fold)),
                case al_truthy(Fold) of
                    true ->
                        al_cons([wa, i64, [load, i64, bp, 0]], xa_air_rt_w2p_append(
                    xa_air_rt_w2p_lc_binds(wa, ta, lw),
                    al_cons([wb, i64, [load, i64, ['ptr+', bp, n], -8]], xa_air_rt_w2p_lc_binds(wb, tb, b))
                ));
                    false -> [[lw, i64, [load, i64, bp, 0]], [b, i64, [load, i64, ['ptr+', bp, n], -8]]]
                end,
                ['xor', b, ['+', ['+', seed, n], 2135587861]],
                [
                    'and',
                    ['==', [load, i64, nvp, 6], n],
                    ['==', [load, i64, nvp, 14], lw],
                    ['==', [load, i64, ['ptr+', nvp, n], 6], b]
                ],
                xa_air_rt_w2p_cls_miss(Fold, n, "rt_w2p_intern_long_fold", w2)
            )
        ]
    ].

%% Final let* bindings of the n >= 17-byte hash, from the last two qwords la and lb and the absorbed acc.
xa_air_rt_w2p_sym_hash_tail() ->
    [
        [xa, i64, ['xor', la, seed]],
        [yb, i64, ['xor', lb, acc]],
        [hm, i64, ['xor', ['*', xa, yb], [umulh, xa, yb]]],
        [h, i64, ['xor', hm, [shr, hm, 32]]]
    ].

%% Alien-S let* binding h, the keyed wymix hash of the n >= 17-byte name at buf, around `body`: acc = seed + K + n
%% absorbs each prefix qword before the last 16 bytes via keyed 128-bit wymix(acc, q ^ seed), then finishes with
%% 128-bit keyed wymix(q[n-16] ^ seed, q[n-8] ^ acc), h = m ^ (m >> 32).
xa_air_rt_w2p_sym_hash_let(Fold, Body) ->
    [
        'let*',
        [
            [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
            [acc, i64, ['+', ['+', seed, n], 2135587861]],
            [p, i64, buf],
            [e, i64, ['+', buf, ['-', n, 16]]]
        ],
        [
            while,
            ['u<', p, e],
            [
                'let*',
                case al_truthy(Fold) of
                    true -> al_cons([w, i64, [load, i64, ['i64->ptr', p], 0]], xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(w, t1, lw), [[x, i64, ['xor', lw, seed]]]));
                    false -> [[x, i64, ['xor', [load, i64, ['i64->ptr', p], 0], seed]]]
                end,
                ['set!', acc, ['xor', ['*', acc, x], [umulh, acc, x]]],
                ['set!', p, ['+', p, 8]]
            ]
        ],
        ['let*' | al_cons(case al_truthy(Fold) of
            true ->
                al_cons([wa, i64, [load, i64, ['i64->ptr', e], 0]], xa_air_rt_w2p_append(
            xa_air_rt_w2p_lc_binds(wa, ta, la),
            al_cons([wb, i64, [load, i64, ['i64->ptr', e], 8]], xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(wb, tb, lb), xa_air_rt_w2p_sym_hash_tail()))
        ));
            false -> [[la, i64, [load, i64, ['i64->ptr', e], 0]] | al_cons([lb, i64, [load, i64, ['i64->ptr', e], 8]], xa_air_rt_w2p_sym_hash_tail())]
        end, Body)]
    ].

%% rt_w2p_sym_hash, the case-folding n >= 17-byte name hash (rt_w2p_intern_xlong_fold and the cold string->symbol path).
xa_air_rt_w2p_sym_hash_routine() ->
    [
        routine,
        "rt_w2p_sym_hash",
        [[buf, i64], [n, i64]],
        '->',
        [i64],
        [attrs, noguard],
        xa_air_rt_w2p_sym_hash_let(true, [[ret, h]])
    ].

%% rt_w2p_intern_xlong_core: compact frameless 2-arg bucket lookup for 17..32B names (miss path of C3 cache).
%% Handles 17..24B (3 qwords, 0 loops) and 25..32B (4 qwords, 0 loops) with [cur+16]==h filtering and zero spills.
xa_air_rt_w2p_intern_xlong_core_routine() ->
    [
        routine,
        "rt_w2p_intern_xlong_core",
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'if',
            ['u<=', n, 24],
            [
                'let*',
                [
                    [bp, ptr, ['i64->ptr', buf]],
                    [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                    [acc0, i64, ['+', ['+', seed, n], 2135587861]],
                    [x0, i64, ['xor', [load, i64, bp, 0], seed]],
                    [acc1, i64, ['xor', ['*', acc0, x0], [umulh, acc0, x0]]],
                    [e, ptr, ['ptr+', bp, ['-', n, 16]]],
                    [xa, i64, ['xor', [load, i64, e, 0], seed]],
                    [yb, i64, ['xor', [load, i64, e, 8], acc1]],
                    [hm, i64, ['xor', ['*', xa, yb], [umulh, xa, yb]]],
                    [h, i64, ['xor', hm, [shr, hm, 32]]],
                    [cur, i64, 0]
                ],
                al_cons(progn, xa_air_rt_w2p_sym_probe_opt(
                    nil,
                    [
                        'and',
                        ['==', [load, i64, nvp, 6], n],
                        ['==', [load, i64, nvp, 14], [load, i64, bp, 0]],
                        ['==', [load, i64, ['ptr+', nvp, n], -2], [load, i64, ['ptr+', bp, n], -16]],
                        ['==', [load, i64, ['ptr+', nvp, n], 6], [load, i64, ['ptr+', bp, n], -8]]
                    ],
                    [tailcall, "rt_w2p_xlong_miss", ['ptr->i64', bp], n, h]
                ))
            ],
            [
                'let*',
                [
                    [bp, ptr, ['i64->ptr', buf]],
                    [seed, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]],
                    [acc0, i64, ['+', ['+', seed, n], 2135587861]],
                    [x0, i64, ['xor', [load, i64, bp, 0], seed]],
                    [acc1, i64, ['xor', ['*', acc0, x0], [umulh, acc0, x0]]],
                    [x1, i64, ['xor', [load, i64, bp, 8], seed]],
                    [acc2, i64, ['xor', ['*', acc1, x1], [umulh, acc1, x1]]],
                    [e, ptr, ['ptr+', bp, ['-', n, 16]]],
                    [xa, i64, ['xor', [load, i64, e, 0], seed]],
                    [yb, i64, ['xor', [load, i64, e, 8], acc2]],
                    [hm, i64, ['xor', ['*', xa, yb], [umulh, xa, yb]]],
                    [h, i64, ['xor', hm, [shr, hm, 32]]],
                    [cur, i64, 0]
                ],
                al_cons(progn, xa_air_rt_w2p_sym_probe_opt(
                    nil,
                    [
                        'and',
                        ['==', [load, i64, nvp, 6], n],
                        ['==', [load, i64, nvp, 14], [load, i64, bp, 0]],
                        ['==', [load, i64, nvp, 22], [load, i64, bp, 8]],
                        ['==', [load, i64, ['ptr+', nvp, n], -2], [load, i64, ['ptr+', bp, n], -16]],
                        ['==', [load, i64, ['ptr+', nvp, n], 6], [load, i64, ['ptr+', bp, n], -8]]
                    ],
                    [tailcall, "rt_w2p_xlong_miss", ['ptr->i64', bp], n, h]
                ))
            ]
        ]
    ].

%% Compact cold raw-miss helpers shared across 2..7B, 8..16B, and 17..32B symbol lookups: skip the redundant
%% case-folding bucket walk whenever the input bytes contain zero ASCII A-Z characters.
xa_air_rt_w2p_raw_miss_routines() ->
    [
        [
            routine,
            "rt_w2p_short_miss",
            [[buf, i64], [n, i64], [lw, i64], [h, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                xa_air_rt_w2p_up_binds(lw, tu1, up1),
                [
                    'if',
                    ['==', up1, 0],
                    [tailcall, "rt_intern_buf_miss", buf, n, ['and', h, 16383], h],
                    [tailcall, "rt_w2p_intern_fold", buf, n]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_long_miss",
            [[buf, i64], [n, i64], [lw, i64], [b, i64], [h, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                xa_air_rt_w2p_append(xa_air_rt_w2p_up_binds(lw, tu1, up1), xa_air_rt_w2p_up_binds(b, tu2, up2)),
                [
                    'if',
                    ['==', ['or', up1, up2], 0],
                    [tailcall, "rt_intern_buf_miss", buf, n, ['and', h, 16383], h],
                    [tailcall, "rt_w2p_intern_long_fold", buf, n]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_xlong_miss",
            [[buf, i64], [n, i64], [h, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[p, i64, buf], [e, i64, ['+', buf, ['-', n, 8]]]],
                [
                    while,
                    ['u<', p, e],
                    [
                        'let*',
                        al_cons([w, i64, [load, i64, ['i64->ptr', p], 0]], xa_air_rt_w2p_up_binds(w, tu, u)),
                        ['if', ['!=', u, 0], [tailcall, "rt_w2p_intern_xlong_fold", buf, n]]
                    ],
                    ['set!', p, ['+', p, 8]]
                ],
                [
                    'let*',
                    al_cons([w, i64, [load, i64, ['i64->ptr', e], 0]], xa_air_rt_w2p_up_binds(w, tu, u)),
                    [
                        'if',
                        ['==', u, 0],
                        [tailcall, "rt_intern_buf_miss", buf, n, ['and', h, 16383], h],
                        [tailcall, "rt_w2p_intern_xlong_fold", buf, n]
                    ]
                ]
            ]
        ]
    ].

%% rt_w2p_intern_xlong, the frameless n >= 17 lookup: 17..32B tailcalls loop-free hash-filtered rt_w2p_intern_xlong_core.
xa_air_rt_w2p_intern_xlong_routine() ->
    [
        routine,
        "rt_w2p_intern_xlong",
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        ['if', ['u<=', n, 32], [tailcall, "rt_w2p_intern_xlong_core", buf, n]],
        ['if', ['u>', n, 1024], ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w2p_sb_sym_cap"]]],
        xa_air_rt_w2p_sym_hash_let(
            nil,
            [
                [
                    'let',
                    [[bp, ptr, ['i64->ptr', buf]], [cur, i64, 0]],
                    [
                        impl,
                        [
                            'x86-64',
                            [
                                'set!',
                                cur,
                                [
                                    loadx,
                                    i64,
                                    ['i64->ptr', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                                    ['and', h, 16383],
                                    8,
                                    0
                                ]
                            ]
                        ],
                        [
                            portable,
                            [
                                'set!',
                                cur,
                                [
                                    'load-acq',
                                    i64,
                                    [
                                        'i64->ptr',
                                        ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, ['and', h, 16383], 3]]
                                    ],
                                    0
                                ]
                            ]
                        ]
                    ],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', cur], 16], h],
                            [
                                'let',
                                [[nvp, ptr, ['i64->ptr', [load, i64, ['i64->ptr', cur], 8]]]],
                                [
                                    'if',
                                    ['==', [load, i64, nvp, 6], n],
                                    [
                                        'if',
                                        ['and', ['==', [load, i64, ['ptr+', nvp, n], -2], la], ['==', [load, i64, ['ptr+', nvp, n], 6], lb]],
                                        [
                                            'let',
                                            [[j, i64, 0], [jn, i64, [shr, ['-', n, 9], 3]]],
                                            [
                                                while,
                                                ['<', j, jn],
                                                [
                                                    'if',
                                                    ['!=', [loadx, i64, bp, j, 8, 0], [loadx, i64, nvp, j, 8, 14]],
                                                    [tailcall, "rt_w2p_intern_xlong_fold", ['ptr->i64', bp], n]
                                                ],
                                                ['set!', j, ['+', j, 1]]
                                            ],
                                            [ret, ['i64->val', ['+', cur, 3]]]
                                        ],
                                        [tailcall, "rt_w2p_intern_xlong_fold", ['ptr->i64', bp], n]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 24]]
                    ],
                    [tailcall, "rt_w2p_intern_xlong_fold", ['ptr->i64', bp], n]
                ]
            ]
        )
    ].

%% Case-folding n >= 17 lookup (rt_w2p_intern_xlong's retry): hashes via rt_w2p_sym_hash, then compares each
%% qword SWAR-lowercased so mixed-case long symbols hit directly without deferring to rt_w2p_intern_ci.
xa_air_rt_w2p_intern_xlong_fold_routine() ->
    [
        routine,
        "rt_w2p_intern_xlong_fold",
        [[buf, i64], [n, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[h, i64, [call, "rt_w2p_sym_hash", buf, n]], [bp, ptr, ['i64->ptr', buf]], [cur, i64, 0]],
            [
                impl,
                [
                    'x86-64',
                    [
                        'set!',
                        cur,
                        [
                            loadx,
                            i64,
                            ['i64->ptr', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                            ['and', h, 16383],
                            8,
                            0
                        ]
                    ]
                ],
                [
                    portable,
                    [
                        'set!',
                        cur,
                        [
                            'load-acq',
                            i64,
                            [
                                'i64->ptr',
                                ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, ['and', h, 16383], 3]]
                            ],
                            0
                        ]
                    ]
                ]
            ],
            [
                while,
                ['!=', cur, 0],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', cur], 16], h],
                    [
                        'let',
                        [[nvp, ptr, ['i64->ptr', [load, i64, ['i64->ptr', cur], 8]]]],
                        [
                            'if',
                            ['==', [load, i64, nvp, 6], n],
                            [
                                'let',
                                [[j, i64, 0], [jn, i64, [shr, ['-', n, 1], 3]]],
                                [
                                    while,
                                    ['<', j, jn],
                                    [
                                        'let*',
                                        al_cons([w, i64, [loadx, i64, bp, j, 8, 0]], xa_air_rt_w2p_lc_binds(w, t1, lw)),
                                        [
                                            'if',
                                            ['!=', lw, [loadx, i64, nvp, j, 8, 14]],
                                            [tailcall, "rt_w2p_intern_ci", ['ptr->i64', bp], n, h]
                                        ]
                                    ],
                                    ['set!', j, ['+', j, 1]]
                                ],
                                [
                                    'let*',
                                    al_cons([wt, i64, [load, i64, ['ptr+', bp, n], -8]], xa_air_rt_w2p_lc_binds(wt, tt, lwt)),
                                    ['if', ['==', lwt, [load, i64, ['ptr+', nvp, n], 6]], [ret, ['i64->val', ['+', cur, 3]]]],
                                    [tailcall, "rt_w2p_intern_ci", ['ptr->i64', bp], n, h]
                                ]
                            ]
                        ]
                    ]
                ],
                ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 24]]
            ],
            [tailcall, "rt_intern_buf_miss", ['ptr->i64', bp], n, ['and', h, 16383], h]
        ]
    ].

%% Compact Wave 2 symbol interning tail routines (part 1).
% local
xa_air_rt_w2p_stail_g_1() ->
    [
        [
            routine,
            "rt_w2p_sym_c1_miss",
            [['$x7', buf, n, key, off]],
            '->',
            [val],
            [
                'let',
                [[res, val, [call, "rt_w2p_intern_str_short", buf, n]]],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['val->i64', res], 7], 3],
                        ['!=', ['tc-load', sandbox], 2],
                        ['!=', ['tc-load', 'non-main'], 1],
                        ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0], 0]
                    ],
                    [
                        '$x8',
                        [
                            tc,
                            ['tc-load', base],
                            ep,
                            ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1],
                            cur_ep,
                            [load, i64, ['i64->ptr', ['+', tc, 73712]], 0]
                        ],
                        [
                            '$x11',
                            ['!=', cur_ep, ep],
                            ['$x12', cur_ep, [memset, ['i64->ptr', ['+', tc, 81920]], [trunc, i8, 0], 16384]],
                            [store, i64, ['i64->ptr', ['+', tc, 73712]], 0, ep]
                        ],
                        [
                            'let',
                            [[ent, ptr, ['i64->ptr', ['+', ['+', tc, 81920], off]]]],
                            [store, i64, ent, 0, key],
                            [store, val, ent, 8, res]
                        ]
                    ]
                ],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_w2p_sym_c1_ptr_miss",
            [['$x7', buf, n, key, off]],
            '->',
            [val],
            [
                'let',
                [[res, val, [call, "rt_w2p_intern_ptr_core", buf, n]]],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['val->i64', res], 7], 3],
                        ['!=', ['tc-load', sandbox], 2],
                        ['!=', ['tc-load', 'non-main'], 1],
                        ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0], 0]
                    ],
                    [
                        '$x8',
                        [
                            tc,
                            ['tc-load', base],
                            ep,
                            ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1],
                            cur_ep,
                            [load, i64, ['i64->ptr', ['+', tc, 73712]], 0]
                        ],
                        [
                            '$x11',
                            ['!=', cur_ep, ep],
                            ['$x12', cur_ep, [memset, ['i64->ptr', ['+', tc, 81920]], [trunc, i8, 0], 16384]],
                            [store, i64, ['i64->ptr', ['+', tc, 73712]], 0, ep]
                        ],
                        [
                            'let',
                            [[ent, ptr, ['i64->ptr', ['+', ['+', tc, 81920], off]]]],
                            [store, i64, ent, 0, key],
                            [store, val, ent, 8, res]
                        ]
                    ]
                ],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_w2p_sym_c2_miss",
            [['$x7', buf, n, q0, q1, off]],
            '->',
            [val],
            [
                'let',
                [[res, val, [call, "rt_w2p_intern_long_core", buf, n]]],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['val->i64', res], 7], 3],
                        ['!=', ['tc-load', sandbox], 2],
                        ['!=', ['tc-load', 'non-main'], 1],
                        ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0], 0]
                    ],
                    [
                        '$x8',
                        [
                            tc,
                            ['tc-load', base],
                            ep,
                            ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1],
                            cur_ep,
                            ['$x6', ['+', tc, 73720], 0]
                        ],
                        [
                            '$x11',
                            ['!=', cur_ep, ep],
                            ['$x12', cur_ep, [memset, ['i64->ptr', ['+', tc, 98304]], [trunc, i8, 0], 16384]],
                            [store, i64, ['i64->ptr', ['+', tc, 73720]], 0, ep]
                        ],
                        [
                            'let',
                            [[ent, ptr, ['i64->ptr', ['$x40', tc, 98304, off]]]],
                            ['$x3', ent, 0, q0, 8, q1, 16, n],
                            [store, val, ent, 24, res]
                        ]
                    ]
                ],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_w2p_sym_c3_miss",
            [['$x7', buf, n, q0, q1, q2, q3]],
            '->',
            [val],
            [
                'let',
                [[res, val, [call, "rt_w2p_intern_xlong_core", buf, n]]],
                [
                    'if',
                    [
                        'and',
                        ['==', ['and', ['val->i64', res], 7], 3],
                        ['!=', ['tc-load', sandbox], 2],
                        ['!=', ['tc-load', 'non-main'], 1],
                        ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0], 0]
                    ],
                    [
                        '$x8',
                        [
                            tc,
                            ['tc-load', base],
                            ep,
                            ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1],
                            cur_ep,
                            ['$x6', ['+', tc, 73720], 0]
                        ],
                        [
                            '$x11',
                            ['!=', cur_ep, ep],
                            ['$x12', cur_ep, [memset, ['i64->ptr', ['+', tc, 98304]], [trunc, i8, 0], 16384]],
                            [store, i64, ['i64->ptr', ['+', tc, 73720]], 0, ep]
                        ],
                        [
                            'let*',
                            [
                                [
                                    '$x2',
                                    h,
                                    [
                                        '*',
                                        ['xor', ['xor', q0, [shl, q1, 5]], ['xor', [shl, q2, 11], ['xor', [shl, q3, 17], n]]],
                                        -7046029254386353131
                                    ],
                                    off,
                                    ['$x21', h, 51, 8128]
                                ],
                                [ent, ptr, ['i64->ptr', ['$x40', tc, 106496, off]]]
                            ],
                            ['$x3', ent, 0, q0, 8, q1, 16, q2, 24, q3, 32, n],
                            [store, val, ent, 40, res]
                        ]
                    ]
                ],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_intern_buf_long",
            [['$x7', buf, n]],
            val,
            [
                '$x11',
                ['u>', n, 16],
                ['$x16', ['u>', n, 32], "rt_w2p_intern_xlong", buf, n],
                [
                    'let*',
                    [
                        [bp, ptr, ['i64->ptr', buf]],
                        [
                            '$x2',
                            q0,
                            [load, i64, bp, 0],
                            q1,
                            [load, i64, bp, 8],
                            q2,
                            [load, i64, ['ptr+', bp, n], -16],
                            q3,
                            [load, i64, ['ptr+', bp, n], -8],
                            off,
                            [
                                '$x21',
                                [
                                    '*',
                                    ['xor', ['xor', q0, [shl, q1, 5]], ['xor', [shl, q2, 11], ['xor', [shl, q3, 17], n]]],
                                    -7046029254386353131
                                ],
                                51,
                                8128
                            ],
                            tc,
                            ['tc-load', base],
                            ep,
                            ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1]
                        ]
                    ],
                    ['$x16', ['!=', ['$x6', ['+', tc, 73720], 0], ep], "rt_w2p_sym_c3_miss", buf, n, q0, q1, q2, q3],
                    [
                        'let',
                        [[ent, ptr, ['i64->ptr', ['$x40', tc, 106496, off]]]],
                        [
                            '$x14',
                            [
                                'and',
                                ['==', [load, i64, ent, 32], n],
                                ['==', [load, i64, ent, 0], q0],
                                ['==', [load, i64, ent, 8], q1],
                                ['==', [load, i64, ent, 16], q2],
                                ['==', [load, i64, ent, 24], q3]
                            ],
                            [load, val, ent, 40]
                        ],
                        [tailcall, "rt_w2p_sym_c3_miss", buf, n, q0, q1, q2, q3]
                    ]
                ]
            ],
            [
                'let*',
                [
                    [bp, ptr, ['i64->ptr', buf]],
                    [
                        '$x2',
                        q0,
                        [load, i64, bp, 0],
                        q1,
                        [load, i64, ['ptr+', bp, n], -8],
                        off,
                        ['$x21', ['*', ['xor', ['xor', q0, [shl, q1, 5]], n], -7046029254386353131], 51, 8160],
                        tc,
                        ['tc-load', base],
                        ep,
                        ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1]
                    ]
                ],
                ['$x16', ['!=', ['$x6', ['+', tc, 73720], 0], ep], "rt_w2p_sym_c2_miss", buf, n, q0, q1, off],
                [
                    'let',
                    [[ent, ptr, ['i64->ptr', ['$x40', tc, 98304, off]]]],
                    [
                        '$x14',
                        [
                            'and',
                            ['==', [load, i64, ent, 16], n],
                            ['==', [load, i64, ent, 0], q0],
                            ['==', [load, i64, ent, 8], q1]
                        ],
                        [load, val, ent, 24]
                    ],
                    [tailcall, "rt_w2p_sym_c2_miss", buf, n, q0, q1, off]
                ]
            ]
        ]
    ].

%% Compact Wave 2 symbol interning tail routines (part 2).
% local
xa_air_rt_w2p_stail_g_2() ->
    [
        [
            routine,
            "rt_intern_buf_ptr",
            [['$x7', buf, n]],
            val,
            ['if', ['u>=', n, 8], [tailcall, "rt_intern_buf_long", buf, n]],
            ['if', ['==', n, 0], [tailcall, "rt_w2p_intern_empty", buf]],
            [
                'let',
                [[bp, ptr, ['i64->ptr', buf]], [raw, i64, 0]],
                [
                    'if',
                    ['u<', n, 4],
                    [
                        'if',
                        ['==', n, 3],
                        ['set!', raw, ['or', [zext, i64, [load, i16, bp, 0]], [shl, [zext, i64, [load, i8, bp, 2]], 16]]],
                        [
                            'if',
                            ['==', n, 2],
                            ['$x10', raw, [zext, i64, [load, i16, bp, 0]], raw, [zext, i64, [load, i8, bp, 0]]]
                        ]
                    ],
                    [
                        'if',
                        ['==', n, 4],
                        [
                            '$x10',
                            raw,
                            [zext, i64, [load, i32, bp, 0]],
                            raw,
                            [
                                '$x20',
                                [zext, i64, [load, i32, bp, 0]],
                                [zext, i64, [load, i32, ['ptr+', bp, n], -4]],
                                [shl, ['-', n, 4], 3]
                            ]
                        ]
                    ]
                ],
                [
                    '$x8',
                    [
                        key,
                        ['or', raw, [shl, n, 56]],
                        off,
                        ['and', [shr, ['*', key, -7046029254386353131], 50], 16368],
                        tc,
                        ['tc-load', base],
                        ep,
                        ['+', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 1]
                    ],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', ['+', tc, 73712]], 0], ep],
                        [
                            'let',
                            [[ent, ptr, ['i64->ptr', ['+', ['+', tc, 81920], off]]]],
                            ['if', ['==', [load, i64, ent, 0], key], [ret, [load, val, ent, 8]]]
                        ]
                    ],
                    [tailcall, "rt_w2p_sym_c1_ptr_miss", buf, n, key, off]
                ]
            ]
        ],
        [routine, "rt_intern_buf", [['$x7', buf, n]], '->', [val], [tailcall, "rt_intern_buf_ptr", buf, n]],
        [
            routine,
            "rt_b_string_to_symbol",
            [[s, val]],
            val,
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['$x16', ['!=', ['and', ws, 7], 2], "rt_w2p_s2sym_bad"],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ws], 6]]],
                    ['$x16', ['u<', slen, 8], "rt_intern_buf_ptr", ['+', ws, 14], slen],
                    [
                        '$x16',
                        [
                            'or',
                            ['u<=', slen, 512],
                            ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                            ['>', ['tc-load', 'arena-depth'], 0]
                        ],
                        "rt_intern_buf_long",
                        ['+', ws, 14],
                        slen
                    ],
                    [tailcall, "rt_w2p_s2sym_cold", s, slen]
                ]
            ]
        ],
        [routine, "rt_w2p_s2sym_bad", nil, '->', [val], ['call-void', "rt_err_not_str"], [ret, [nil]]],
        [
            routine,
            "rt_w2p_sb_sym_cap",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_sandbox_mem_err"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w2p_s2sym_cold",
            [[s, val], [slen, i64]],
            '->',
            [val],
            ['if', ['u>', slen, 1024], ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w2p_sb_sym_cap"]]],
            [
                'let*',
                [
                    ['$x2', h, [call, "rt_w2p_sym_hash", ['+', ['val->i64', s], 14], slen], bkt, ['and', h, 16383]],
                    [found, val, [call, "rt_w2p_sym_find_bucket", bkt, ['+', ['val->i64', s], 14], slen, h, 1]]
                ],
                ['if', ['!=', ['val->i64', found], 7], [ret, found]],
                [
                    'let*',
                    [
                        [nm, val, [call, "rt_b_string_downcase", s]],
                        [p, i64, [call, "rt_alloc", 32]],
                        [pp, ptr, ['i64->ptr', p]],
                        [
                            '$x2',
                            slot_a,
                            ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, bkt, 3]],
                            head,
                            [load, i64, ['i64->ptr', slot_a], 0]
                        ]
                    ],
                    [store, i64, pp, 0, 8216],
                    [store, val, pp, 8, nm],
                    ['$x3', pp, 16, h, 24, head],
                    ['call-void', "rt_rem_slot", ['+', p, 8], ['val->i64', nm]],
                    ['store-rel', i64, ['i64->ptr', slot_a], 0, p],
                    ['call-void', "rt_w2p_sym_young", bkt],
                    [ret, ['i64->val', ['or', p, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_srsym_slow",
            [[s, val], [i, val], [j, val]],
            '->',
            [val],
            [
                '$x9',
                [wi, ['val->i64', i], wj, ['val->i64', j]],
                [
                    'if',
                    ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]],
                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                ],
                [
                    '$x8',
                    [si, [sar, wi, 3], sj, [sar, wj, 3], ws, ['val->i64', s], ts, ['and', ws, 7], slen, 0, is_slice, 0],
                    [
                        'if',
                        ['==', ts, 2],
                        ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            [progn, ['$x10', slen, [load, i64, ['i64->ptr', ['-', ws, 5]], 24], is_slice, 1]],
                            [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[rlen, i64, ['-', sj, si]]],
                        [
                            'if',
                            ['<=', rlen, 512],
                            [
                                '$x9',
                                [src, 0],
                                [
                                    'if',
                                    ['==', is_slice, 0],
                                    ['set!', src, ['+', ['+', ['-', ['val->i64', s], 2], 16], si]],
                                    [
                                        'let*',
                                        [
                                            [sp, ptr, ['i64->ptr', ['-', ['val->i64', s], 5]]],
                                            [bstr, val, [load, val, sp, 8]],
                                            [off, i64, [load, i64, sp, 16]]
                                        ],
                                        ['set!', src, ['+', ['+', ['-', ['val->i64', bstr], 2], ['+', 16, off]], si]]
                                    ]
                                ],
                                [tailcall, "rt_intern_buf_ptr", src, rlen]
                            ],
                            [
                                'let',
                                [[tmp, val, [call, "rt_str_range_to_str", s, i, j]]],
                                [tailcall, "rt_b_string_to_symbol", tmp]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Raw compact symbol interning tail routine group for w2_par.
% local
xa_air_rt_w2p_stail_raw() ->
    (xa_air_rt_w2p_stail_g_1() ++ xa_air_rt_w2p_stail_g_2()).

%% Public export returning Wave 2 symbol interning tail routines (eagerly expanded).
xa_air_rt_w2p_sym_tail_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_stail_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Returns the symbol interning fast paths: rt_intern_buf_ptr, rt_w2p_intern_str_short, rt_intern_buf_long,
%% rt_w2p_intern_xlong with its 17..32B core and case-folding twins, rt_w2p_intern_empty, rt_intern_buf,
%% string->symbol, and the fused (sym (slice ...)) entry rt_str_range_to_sym with its slow path.
xa_air_rt_w2p_sym_routines() ->
    al_cons(xa_air_rt_w2p_sym_hash_routine(), xa_air_rt_w2p_append(
    [
        [
            routine,
            "rt_w2p_intern_ci",
            [[buf, i64], [n, i64], [h, i64]],
            '->',
            [val],
            [
                'let',
                [[found, val, [call, "rt_w2p_sym_find_bucket", ['and', h, 16383], buf, n, h, 1]]],
                ['if', ['!=', ['val->i64', found], 7], [ret, found]],
                [tailcall, "rt_intern_buf_miss", buf, n, ['and', h, 16383], h]
            ]
        ],
        xa_air_rt_w2p_intern_xlong_fold_routine()
    ],
    al_cons([
        routine,
        "rt_w2p_intern_empty",
        [[buf, i64]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let',
            [[bp, ptr, ['i64->ptr', buf]], [lw, i64, 0]],
            xa_air_rt_w2p_sym_lookup_short(
                nil,
                nil,
                lw,
                ['+', seed, 2135587861],
                ['==', [load, i64, nvp, 6], 0],
                xa_air_rt_w2p_cls_miss(true, 0, nil, nil)
            )
        ]
    ], xa_air_rt_w2p_append(
        xa_air_rt_w2p_raw_miss_routines(),
        [xa_air_rt_w2p_intern_xlong_core_routine() | [xa_air_rt_w2p_intern_xlong_routine() | [xa_air_rt_w2p_intern_long_routine(true) | [xa_air_rt_w2p_intern_long_routine(nil) | [xa_air_rt_w2p_intern_str_short_routine() | [xa_air_rt_w2p_intern_ptr_routine(true) | [xa_air_rt_w2p_intern_ptr_routine(nil) | al_cons(xa_air_rt_w2p_srsym_routine(), xa_air_rt_w2p_sym_tail_routines())]]]]]]]
    ))
)).

%% Compact Wave 2 actor runtime routines (part 1).
% local
xa_air_rt_w2p_actor_g_1() ->
    [
        [
            routine,
            "rt_w2p_mon_alloc",
            nil,
            i64,
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "rt_mon_fl_lock"]],
                    [fl, ptr, ['i64->ptr', ['sym-addr', "rt_mon_freelist"]]]
                ],
                ['call-void', "rt_spin_lock", lk],
                [
                    '$x9',
                    [n, [load, i64, fl, 0]],
                    [
                        '$x12',
                        n,
                        [progn, [store, i64, fl, 0, ['$x6', n, 8]], ['call-void', "rt_spin_unlock", lk], [ret, n]]
                    ]
                ],
                ['call-void', "rt_spin_unlock", lk],
                [ret, [call, "rt_perm_alloc", 16]]
            ]
        ],
        [
            routine,
            "rt_w2p_mon_free",
            [[n, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', n, 0], [ret]],
            [
                'let',
                [
                    [lk, i64, ['sym-addr', "rt_mon_fl_lock"]],
                    [fl, ptr, ['i64->ptr', ['sym-addr', "rt_mon_freelist"]]]
                ],
                ['call-void', "rt_spin_lock", lk],
                [store, i64, ['i64->ptr', n], 8, [load, i64, fl, 0]],
                [store, i64, fl, 0, n],
                ['call-void', "rt_spin_unlock", lk]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_ensure_self",
            nil,
            i64,
            [
                '$x8',
                [tc, ['tc-load', base], cur_act, [load, i64, ['i64->ptr', ['+', tc, 264]], 0]],
                ['$x14', ['!=', cur_act, 0], cur_act],
                [
                    '$x9',
                    [
                        tk,
                        ['tc-load', 'thread-kind'],
                        nid,
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0],
                        lid,
                        0
                    ],
                    ['set!', lid, ['and', tk, 4294967295]],
                    [
                        '$x11',
                        ['==', lid, 0],
                        ['set!', lid, ['if', ['!=', ['tc-load', 'non-main'], 0], [call, "rt_w2p_alloc_local_id"], 1]],
                        ['tc-store', 'thread-kind', ['or', [shl, nid, 32], lid]]
                    ],
                    [
                        '$x9',
                        [act, [call, "rt_perm_alloc", 120]],
                        ['if', ['==', act, 0], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                        [memset, ['i64->ptr', act], [trunc, i8, 0], 120],
                        [store, i64, ['i64->ptr', act], 0, lid],
                        ['store-rel', i64, ['i64->ptr', act], 40, 1],
                        [
                            'let*',
                            [
                                ['$x2', alk, ['sym-addr', "rt_actor_lock"], bkt, ['and', lid, 1023]],
                                [slot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, bkt, 3]]]]
                            ],
                            ['call-void', "rt_spin_lock", alk],
                            [store, i64, ['i64->ptr', act], 8, [load, i64, slot, 0]],
                            ['store-rel', i64, slot, 0, act],
                            ['call-void', "rt_spin_unlock", alk]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 264]], 0, act],
                        [ret, act]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_lookup",
            [[local_id, i64]],
            i64,
            [
                '$x9',
                [lid, ['and', local_id, 4294967295], cur, 0],
                [
                    impl,
                    [
                        'x86-64',
                        [
                            'set!',
                            cur,
                            [loadx, i64, ['i64->ptr', ['sym-addr', "rt_actor_buckets"]], ['and', lid, 1023], 8, 0]
                        ]
                    ],
                    [
                        portable,
                        [
                            'set!',
                            cur,
                            [
                                'load-acq',
                                i64,
                                ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, ['and', lid, 1023], 3]]],
                                0
                            ]
                        ]
                    ]
                ],
                [
                    while,
                    ['!=', cur, 0],
                    ['if', ['==', [load, i64, ['i64->ptr', cur], 0], lid], [ret, cur]],
                    ['set!', cur, ['load-acq', i64, ['i64->ptr', cur], 8]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_unlink",
            [[act, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [
                        '$x2',
                        lid,
                        ['and', [load, i64, ['i64->ptr', act], 0], 4294967295],
                        alk,
                        ['sym-addr', "rt_actor_lock"],
                        bkt,
                        ['and', lid, 1023]
                    ],
                    [slot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, bkt, 3]]]]
                ],
                ['call-void', "rt_spin_lock", alk],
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
                ['call-void', "rt_spin_unlock", alk]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_push_msg",
            [['$x7', act, msg]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[ap, ptr, ['i64->ptr', act]], [mp, ptr, ['i64->ptr', msg]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [hd, ['load-acq', i64, ap, 16]],
                        ['$x11', ['==', hd, 1], ['call-void', "rt_w2p_msg_free", msg], [ret]],
                        [store, i64, mp, 0, hd],
                        ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ap, 16, hd, msg], ['if', ok, [break]]]
                    ]
                ],
                ['$x12', ['and', [xadd, i64, ap, 32, 2], 1], ['sys-void', futex, ['+', act, 32], 129, 1, 0, 0, 0]]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_send_if_alive",
            [['$x7', act, msg]],
            i64,
            [
                'let',
                [[ap, ptr, ['i64->ptr', act]], [mp, ptr, ['i64->ptr', msg]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [hd, ['load-acq', i64, ap, 16]],
                        ['if', ['==', hd, 1], [ret, 0]],
                        [store, i64, mp, 0, hd],
                        ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ap, 16, hd, msg], ['if', ok, [break]]]
                    ]
                ],
                ['$x12', ['and', [xadd, i64, ap, 32, 2], 1], ['sys-void', futex, ['+', act, 32], 129, 1, 0, 0, 0]],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_drain_lifo",
            [[act, i64]],
            i64,
            [
                'let*',
                [[ap, ptr, ['i64->ptr', act]], [cur, i64, [xchg, i64, ap, 16, 0]]],
                ['if', ['==', cur, 0], [ret, 0]],
                [
                    'let',
                    [[rev, i64, 0]],
                    [
                        while,
                        ['!=', cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                            [store, i64, ['i64->ptr', cur], 0, rev],
                            ['$x10', rev, cur, cur, nxt]
                        ]
                    ],
                    [store, i64, ap, 24, rev],
                    [ret, rev]
                ]
            ]
        ]
    ].

%% Compact Wave 2 actor runtime routines (part 2).
% local
xa_air_rt_w2p_actor_g_2() ->
    [
        [
            routine,
            "rt_w2p_cap_copy_one",
            [['$x7', vw, ns, hp, os, ob, n_used, memo_base, bump_slot, dst_tc]],
            i64,
            [
                'let',
                [[tg, i64, ['and', vw, 7]]],
                ['if', ['or', ['==', tg, 0], ['==', vw, 7]], [ret, vw]],
                [
                    '$x9',
                    [obj, ['-', vw, tg], midx, -1],
                    [
                        'if',
                        ['and', ['!=', ns, 0], ['u>=', obj, ns], ['u<', obj, hp]],
                        ['set!', midx, [shr, ['-', obj, ns], 3]],
                        [
                            '$x15',
                            ['and', ['!=', os, 0], ['u>=', obj, os], ['u<', obj, ob]],
                            midx,
                            ['+', [shr, n_used, 3], [shr, ['-', obj, os], 3]]
                        ]
                    ],
                    [
                        'if',
                        ['<', midx, 0],
                        [
                            progn,
                            [
                                'if',
                                ['and', ['==', tg, 5], ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 40]],
                                [ret, -1]
                            ],
                            [
                                'if',
                                ['or', ['==', tg, 2], ['==', tg, 5]],
                                [
                                    'let',
                                    [[hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                                    [
                                        'if',
                                        ['or', ['!=', ['and', hdr, 4], 0], ['==', ['and', hdr, 248], 144]],
                                        ['if', ['==', [call, "rt_w2p_sbin_register_tc", dst_tc, ['-', obj, 16]], 0], [ret, -3]]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['==', tg, 5], ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 176]],
                                [
                                    'let',
                                    [[pend, i64, ['load-acq', i64, ['i64->ptr', obj], 16]]],
                                    [
                                        'if',
                                        ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                                        ['store-rel', i64, ['i64->ptr', ['+', pend, 64]], 0, 1]
                                    ]
                                ]
                            ],
                            [ret, vw]
                        ]
                    ],
                    [
                        'let*',
                        [[mp, ptr, ['i64->ptr', ['+', memo_base, [shl, midx, 3]]]], [cached, i64, [load, i64, mp, 0]]],
                        ['if', ['!=', cached, 0], [ret, cached]],
                        [
                            '$x8',
                            [hdr, [load, i64, ['i64->ptr', obj], 0], sub, ['and', hdr, 248], totb, [shr, hdr, 8]],
                            ['if', ['and', ['==', tg, 5], ['==', sub, 40]], [ret, -1]],
                            [
                                'if',
                                ['and', ['==', tg, 5], ['==', sub, 176]],
                                [
                                    'let',
                                    [[pend, i64, ['load-acq', i64, ['i64->ptr', obj], 16]]],
                                    [
                                        'if',
                                        ['and', ['!=', pend, 0], ['!=', pend, 1], ['!=', pend, 2]],
                                        ['store-rel', i64, ['i64->ptr', ['+', pend, 64]], 0, 1]
                                    ]
                                ]
                            ],
                            [
                                'let*',
                                [[bp, ptr, ['i64->ptr', bump_slot]], ['$x2', dst, [load, i64, bp, 0], nv, ['or', dst, tg]]],
                                [store, i64, bp, 0, ['+', dst, totb]],
                                [store, i64, mp, 0, nv],
                                [memcpy, ['i64->ptr', dst], ['i64->ptr', obj], totb],
                                [
                                    'if',
                                    ['and', ['==', tg, 5], ['==', sub, 176]],
                                    [
                                        'let',
                                        [[pend2, i64, ['load-acq', i64, ['i64->ptr', dst], 16]]],
                                        [
                                            'if',
                                            ['and', ['!=', pend2, 0], ['!=', pend2, 1], ['!=', pend2, 2]],
                                            [
                                                'if',
                                                ['==', [call, "rt_w1s_fut_weak_reg_tc", dst_tc, dst, pend2, 0], 0],
                                                [ret, -3],
                                                [xadd, i64, ['i64->ptr', ['+', pend2, 56]], 0, 1]
                                            ]
                                        ]
                                    ]
                                ],
                                [ret, nv]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w2p_copy_capture",
            [[clo, val], [dst_tc, i64]],
            '->',
            [val, i64, i64, i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [
                        '$x2',
                        cw,
                        ['val->i64', clo],
                        cobj,
                        ['-', cw, 4],
                        ns,
                        ['tc-load', 'nursery-start'],
                        hp,
                        ['hp-get'],
                        os,
                        ['tc-load', 'old-start'],
                        ob,
                        ['tc-load', 'old-bump']
                    ],
                    [in_n, b1, ['and', ['!=', ns, 0], ['u>=', cobj, ns], ['u<', cobj, hp]]],
                    [in_o, b1, ['and', ['!=', os, 0], ['u>=', cobj, os], ['u<', cobj, ob]]]
                ],
                ['if', ['not', ['or', in_n, in_o]], [ret, clo, 0, 0, 0]],
                [
                    '$x8',
                    [
                        n_used,
                        ['if', ['and', ['!=', ns, 0], ['u>', hp, ns]], ['and', ['+', ['-', hp, ns], 7], -8], 0],
                        o_used,
                        ['if', ['and', ['!=', os, 0], ['u>', ob, os]], ['and', ['+', ['-', ob, os], 7], -8], 0],
                        pgz,
                        ['if', ['==', ['arch-id'], 1], 16384, 4096],
                        cap_sz0,
                        [
                            'if',
                            ['==', ['arch-id'], 1],
                            ['and', ['$x40', n_used, o_used, 16383], -16384],
                            ['and', ['$x40', n_used, o_used, 4095], -4096]
                        ],
                        cap_sz,
                        ['if', ['u<', cap_sz0, pgz], pgz, cap_sz0],
                        tot_map,
                        [shl, cap_sz, 1],
                        m,
                        [sys, mmap, 0, tot_map, 3, 34, -1, 0]
                    ],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, [nil], -3, 0, 0]],
                    [
                        '$x8',
                        [memo_base, ['+', m, cap_sz], bump_slot, ['ptr->i64', [alloca, 8]]],
                        [store, i64, ['i64->ptr', bump_slot], 0, m],
                        [
                            '$x9',
                            [ncw, [call, "rt_w2p_cap_copy_one", cw, ns, hp, os, ob, n_used, memo_base, bump_slot, dst_tc]],
                            [
                                '$x11',
                                ['or', ['==', ncw, -1], ['==', ncw, -3]],
                                ['sys-void', munmap, m, tot_map],
                                [ret, [nil], ncw, 0, 0]
                            ],
                            [
                                '$x9',
                                [scan, m],
                                [
                                    while,
                                    ['u<', scan, [load, i64, ['i64->ptr', bump_slot], 0]],
                                    [
                                        '$x8',
                                        [
                                            hdr,
                                            [load, i64, ['i64->ptr', scan], 0],
                                            sub,
                                            ['and', hdr, 248],
                                            totb,
                                            [shr, hdr, 8],
                                            sbeg,
                                            0,
                                            send,
                                            0
                                        ],
                                        [
                                            'if',
                                            ['==', sub, 8],
                                            [progn, ['set!', sbeg, ['+', scan, 8]], ['set!', send, ['+', scan, 24]]],
                                            [
                                                'if',
                                                [
                                                    'or',
                                                    ['==', sub, 24],
                                                    ['==', sub, 64],
                                                    ['==', sub, 120],
                                                    ['==', sub, 152],
                                                    ['==', sub, 176],
                                                    ['==', sub, 200]
                                                ],
                                                [progn, ['set!', sbeg, ['+', scan, 8]], ['set!', send, ['+', scan, 16]]],
                                                [
                                                    'if',
                                                    ['==', sub, 168],
                                                    [progn, ['set!', sbeg, ['+', scan, 16]], ['set!', send, ['+', scan, 24]]],
                                                    [
                                                        'if',
                                                        ['==', sub, 32],
                                                        [progn, ['set!', sbeg, ['+', scan, 32]], ['set!', send, ['+', scan, totb]]],
                                                        [
                                                            'if',
                                                            ['or', ['==', sub, 104], ['==', sub, 232]],
                                                            [progn, ['set!', sbeg, ['+', scan, 16]], ['set!', send, ['+', scan, totb]]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[p, i64, sbeg]],
                                            [
                                                while,
                                                ['u<', p, send],
                                                [
                                                    '$x8',
                                                    [
                                                        ov,
                                                        [load, i64, ['i64->ptr', p], 0],
                                                        nv,
                                                        [call, "rt_w2p_cap_copy_one", ov, ns, hp, os, ob, n_used, memo_base, bump_slot, dst_tc]
                                                    ],
                                                    [
                                                        '$x11',
                                                        ['or', ['==', nv, -1], ['==', nv, -3]],
                                                        ['sys-void', munmap, m, tot_map],
                                                        [ret, [nil], nv, 0, 0]
                                                    ],
                                                    [store, i64, ['i64->ptr', p], 0, nv]
                                                ],
                                                ['set!', p, ['+', p, 8]]
                                            ]
                                        ],
                                        ['set!', scan, ['+', scan, totb]]
                                    ]
                                ]
                            ],
                            [
                                '$x8',
                                [
                                    final_bump,
                                    [load, i64, ['i64->ptr', bump_slot], 0],
                                    keep_end,
                                    [
                                        '+',
                                        m,
                                        [
                                            'if',
                                            ['==', ['arch-id'], 1],
                                            ['and', ['+', ['-', final_bump, m], 16383], -16384],
                                            ['and', ['+', ['-', final_bump, m], 4095], -4096]
                                        ]
                                    ],
                                    unmap_beg,
                                    keep_end,
                                    unmap_sz,
                                    ['-', ['+', m, tot_map], unmap_beg]
                                ],
                                ['if', ['>', unmap_sz, 0], ['sys-void', munmap, unmap_beg, unmap_sz]],
                                [ret, ['i64->val', ncw], m, final_bump, keep_end]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_make_pid",
            [[node, val], [local, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 8],
            [
                '$x9',
                [wn, ['val->i64', node], wl, ['val->i64', local]],
                [
                    '$x11',
                    ['or', ['!=', ['and', wn, 7], 0], ['!=', ['and', wl, 7], 0]],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_pid_rng"]],
                    [ret, [nil]]
                ],
                [
                    '$x9',
                    [ni, [sar, wn, 3], li, [sar, wl, 3]],
                    [
                        '$x11',
                        ['or', ['<', ni, 0], ['u>', ni, 4294967295], ['<', li, 0], ['u>', li, 4294967295]],
                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_pid_rng"]],
                        [ret, [nil]]
                    ],
                    [
                        '$x9',
                        [raw, ['or', [shl, ni, 32], ['and', li, 4294967295]], p, [call, "rt_alloc", 16]],
                        ['$x3', ['i64->ptr', p], 0, 4168, 8, raw],
                        [ret, ['i64->val', ['or', p, 5]]]
                    ]
                ]
            ]
        ]
    ].

%% Compact Wave 2 actor runtime routines (part 3).
% local
xa_air_rt_w2p_actor_g_3() ->
    [
        [
            routine,
            "rt_b_pidp",
            [[x, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
                [
                    'if',
                    ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 72],
                    [ret, ['$alien:sym:true']]
                ],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_b_self",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [call, "rt_w2p_actor_ensure_self"],
            [
                '$x8',
                [
                    nid,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0],
                    lid,
                    ['and', ['tc-load', 'thread-kind'], 4294967295],
                    raw,
                    ['or', [shl, nid, 32], lid],
                    p,
                    [call, "rt_alloc", 16]
                ],
                ['$x3', ['i64->ptr', p], 0, 4168, 8, raw],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_w2p_actor_exit_cleanup",
            [['$x7', act, err_flag]],
            '->',
            nil,
            ['call-void', "rt_w2p_actor_unlink", act],
            [
                '$x9',
                [mlk, ['+', act, 48], mons, 0],
                ['call-void', "rt_spin_lock", mlk],
                ['store-rel', i64, ['i64->ptr', act], 40, 0],
                ['set!', mons, [load, i64, ['i64->ptr', act], 56]],
                [store, i64, ['i64->ptr', act], 56, 0],
                ['call-void', "rt_spin_unlock", mlk],
                [
                    '$x9',
                    [pend_amsg, [load, i64, ['i64->ptr', act], 88]],
                    [
                        '$x12',
                        pend_amsg,
                        [progn, [store, i64, ['i64->ptr', act], 88, 0], ['call-void', "rt_w2p_msg_free", pend_amsg]]
                    ]
                ],
                [
                    '$x9',
                    [fcur, [load, i64, ['i64->ptr', act], 24]],
                    [store, i64, ['i64->ptr', act], 24, 0],
                    [
                        while,
                        ['!=', fcur, 0],
                        ['$x9', [nxt, ['$x6', fcur, 0]], ['call-void', "rt_w2p_msg_free", fcur], ['set!', fcur, nxt]]
                    ]
                ],
                [
                    '$x9',
                    [lcur, [xchg, i64, ['i64->ptr', act], 16, 1]],
                    [
                        while,
                        ['and', ['!=', lcur, 0], ['!=', lcur, 1]],
                        ['$x9', [nxt, ['$x6', lcur, 0]], ['call-void', "rt_w2p_msg_free", lcur], ['set!', lcur, nxt]]
                    ]
                ],
                ['call-void', "rt_w2p_sbin_release_all", 1],
                [
                    'let',
                    [[tc, i64, ['tc-load', base]]],
                    ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                    ['call-void', "rt_w2p_fut_drain_dead", tc],
                    ['call-void', "rt_w1s_fut_weak_unmap_tab", tc]
                ],
                [
                    '$x12',
                    mons,
                    [
                        '$x8',
                        [
                            nid,
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0],
                            lid,
                            ['and', [load, i64, ['i64->ptr', act], 0], 4294967295],
                            raw_pid,
                            ['or', [shl, nid, 32], lid],
                            mc,
                            mons
                        ],
                        [
                            while,
                            ['!=', mc, 0],
                            [
                                '$x9',
                                [wid, ['$x6', mc, 0], nxt, ['$x6', mc, 8]],
                                ['call-void', "rt_w2p_mon_free", mc],
                                [
                                    '$x9',
                                    [wact, [call, "rt_w2p_actor_lookup", wid]],
                                    [
                                        'if',
                                        ['and', ['!=', wact, 0], ['!=', ['load-acq', i64, ['i64->ptr', wact], 40], 0]],
                                        [
                                            'let',
                                            [[enc, i64, [call, "rt_w2p_msg_alloc", 0]]],
                                            [
                                                '$x12',
                                                enc,
                                                [
                                                    'let',
                                                    [[p, ptr, ['i64->ptr', ['+', enc, 24]]], [plen, i64, 33]],
                                                    [store, i8, p, 0, [trunc, i8, 5]],
                                                    [store, i8, p, 1, [trunc, i8, 4]],
                                                    [store, i32, p, 2, [trunc, i32, 4]],
                                                    ['$x4', p, 6, 100],
                                                    ['$x4', p, 7, 111],
                                                    ['$x4', p, 8, 119],
                                                    ['$x4', p, 9, 110],
                                                    [store, i8, p, 10, [trunc, i8, 5]],
                                                    [store, i8, p, 11, [trunc, i8, 8]],
                                                    [store, i64, p, 12, raw_pid],
                                                    [store, i8, p, 20, [trunc, i8, 5]],
                                                    [store, i8, p, 21, [trunc, i8, 4]],
                                                    [
                                                        '$x13',
                                                        err_flag,
                                                        [
                                                            progn,
                                                            [store, i32, p, 22, [trunc, i32, 6]],
                                                            [store, i8, p, 26, [trunc, i8, 110]],
                                                            [store, i8, p, 27, [trunc, i8, 111]],
                                                            [store, i8, p, 28, [trunc, i8, 114]],
                                                            [store, i8, p, 29, [trunc, i8, 109]],
                                                            [store, i8, p, 30, [trunc, i8, 97]],
                                                            [store, i8, p, 31, [trunc, i8, 108]],
                                                            [store, i8, p, 32, [trunc, i8, 0]],
                                                            ['set!', plen, 33]
                                                        ],
                                                        [
                                                            progn,
                                                            [store, i32, p, 22, [trunc, i32, 5]],
                                                            [store, i8, p, 26, [trunc, i8, 101]],
                                                            [store, i8, p, 27, [trunc, i8, 114]],
                                                            [store, i8, p, 28, [trunc, i8, 114]],
                                                            [store, i8, p, 29, [trunc, i8, 111]],
                                                            [store, i8, p, 30, [trunc, i8, 114]],
                                                            [store, i8, p, 31, [trunc, i8, 0]],
                                                            ['set!', plen, 32]
                                                        ]
                                                    ],
                                                    [store, i64, ['i64->ptr', enc], 16, plen],
                                                    ['$x13', [call, "rt_w2p_actor_send_if_alive", wact, enc], ['call-void', "rt_w2p_msg_free", enc]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', mc, nxt]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact Wave 2 actor runtime routines (part 4).
% local
xa_air_rt_w2p_actor_g_4() ->
    [
        [
            routine,
            "rt_w2p_actor_child_entry",
            [[act, i64]],
            '->',
            nil,
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [store, i64, ['i64->ptr', ['+', tc, 264]], 0, act],
                [impl, [static, [progn]], [linux, ['call-void', "rt_lib_thr_key_set", tc]]],
                [
                    'let*',
                    [
                        [wclo, val, [call, "rt_alloc_clo", ['sym-addr', "rt_w2p_apply_list_entry"], 0, 0, [nil]]],
                        [res, val, ['call-rt', "rt_b_xa_try", wclo]]
                    ],
                    [store, i64, ['i64->ptr', ['+', ['tc-load', base], 63392]], 0, 0],
                    [store, i64, ['i64->ptr', act], 96, 0],
                    [
                        'let*',
                        [
                            [tag, val, [load, val, ['i64->ptr', ['-', ['val->i64', res], 5]], 16]],
                            ['$x2', is_err, ['if', ['!=', [call, "rt_w2p_is_ok_sym", tag], 0], 0, 1], tc1, ['tc-load', base]]
                        ],
                        [
                            'if',
                            ['==', ['$x6', ['+', tc1, 69632], 0], 0],
                            [
                                '$x9',
                                [
                                    ns,
                                    ['tc-load', 'nursery-start'],
                                    nsz,
                                    ['tc-load', 'nursery-size'],
                                    os,
                                    ['tc-load', 'old-start'],
                                    oe,
                                    ['tc-load', 'old-end'],
                                    alt_s,
                                    ['tc-load', 'old-alt-start'],
                                    alt_e,
                                    ['tc-load', 'old-alt-end'],
                                    rb,
                                    ['tc-load', 'remset-buf'],
                                    rc,
                                    ['tc-load', 'remset-cap']
                                ],
                                ['hp-set', 0],
                                ['hl-set', 0],
                                ['tc-store', 'nursery-start', 0],
                                ['tc-store', 'nursery-end', 0],
                                ['tc-store', 'nursery-size', 0],
                                ['tc-store', 'old-start', 0],
                                ['tc-store', 'old-end', 0],
                                ['tc-store', 'old-bump', 0],
                                ['tc-store', 'old-alt-start', 0],
                                ['tc-store', 'old-alt-end', 0],
                                ['tc-store', 'remset-buf', 0],
                                ['tc-store', 'remset-count', 0],
                                ['tc-store', 'remset-cap', 0],
                                ['if', ['and', ['!=', ns, 0], ['>', nsz, 0]], ['sys-void', munmap, ns, nsz]],
                                ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['sys-void', munmap, os, ['-', oe, os]]],
                                [
                                    'if',
                                    ['and', ['!=', alt_s, 0], ['!=', alt_s, os], ['!=', alt_s, ns], ['u>', alt_e, alt_s]],
                                    ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]]
                                ],
                                ['if', ['and', ['!=', rb, 0], ['>', rc, 0]], ['sys-void', munmap, rb, [shl, rc, 3]]]
                            ]
                        ],
                        ['call-void', "rt_w2p_actor_exit_cleanup", act, is_err]
                    ]
                ]
            ],
            [
                impl,
                [static, [progn]],
                [
                    linux,
                    ['call-void', "rt_ffi_cleanup_unwind", 0],
                    ['call-void', "rt_lib_thr_key_clear", ['tc-load', base]]
                ],
                [apple, ['call-void', "rt_ffi_cleanup_unwind", 0]],
                [android, ['call-void', "rt_ffi_cleanup_unwind", 0]]
            ],
            [
                '$x9',
                [
                    sb,
                    ['$x6', act, 64],
                    ssz,
                    [load, i64, ['i64->ptr', act], 72],
                    tc,
                    ['tc-load', base],
                    tid,
                    [call, "rt_pal_thread_handle"]
                ],
                ['call-void', "rt_w2p_dead_push", sb, ssz, tc, tid]
            ]
        ]
    ].

%% Compact Wave 2 actor runtime routines (sub-part 5.1).
% local
xa_air_rt_w2p_actor_g_5_s1() ->
    ['$x9', [amsg, [call, "rt_wire_encode", args, 256]], ['$x9', [lid, [call, "rt_w2p_alloc_local_id"], act, [call, "rt_perm_alloc_try", 120]], [
        '$x11',
        ['==', act, 0],
        ['call-void', "rt_w2p_msg_free", amsg],
        ['call-void', "rt_gc_oom"],
        [ret, [nil]]
    ], [
        impl,
        [
            apple,
            [
                '$x8',
                [
                    semi,
                    [call, "rt_w2p_semi_sz"],
                    nsz,
                    ['if', ['u>', semi, 2097152], 2097152, semi],
                    tc,
                    [call, "rt_w2p_alloc_thread_tc", lid, 1, nsz, 0, 0, 0, 0]
                ],
                [
                    '$x11',
                    ['==', tc, 0],
                    ['call-void', "rt_w2p_msg_free", amsg],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                    [ret, [nil]]
                ],
                [
                    'let-mv',
                    [[c_fn, val], [cap_b, i64], [cap_bump, i64], [cap_e, i64]],
                    [call, "rt_w2p_copy_capture", fn, tc],
                    [
                        '$x11',
                        ['<', cap_b, 0],
                        ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
                        ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                        ['call-void', "rt_w2p_fut_drain_dead", tc],
                        ['call-void', "rt_w1s_fut_weak_unmap_tab", tc],
                        [
                            '$x9',
                            [
                                ns0,
                                [load, i64, ['i64->ptr', tc], 16],
                                rb0,
                                [load, i64, ['i64->ptr', tc], 120],
                                rc0,
                                [load, i64, ['i64->ptr', tc], 136]
                            ],
                            ['if', ['!=', ns0, 0], ['sys-void', munmap, ns0, nsz]],
                            ['if', ['and', ['!=', rb0, 0], ['>', rc0, 0]], ['sys-void', munmap, rb0, [shl, rc0, 3]]]
                        ],
                        ['sys-void', munmap, tc, 131072],
                        ['call-void', "rt_w2p_msg_free", amsg],
                        [
                            'if',
                            ['==', cap_b, -3],
                            ['call-void', "rt_gc_oom"],
                            ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_msg_err"]]
                        ],
                        [ret, [nil]]
                    ],
                    [
                        'if',
                        ['>', cap_b, 0],
                        [
                            'let',
                            [[tp, ptr, ['i64->ptr', tc]]],
                            [store, i64, tp, 40, cap_b],
                            [store, i64, tp, 48, cap_e],
                            [store, i64, tp, 56, cap_bump],
                            [store, i64, tp, 64, 0],
                            [store, i64, tp, 72, 0]
                        ]
                    ],
                    [
                        'let',
                        [[ap, ptr, ['i64->ptr', act]]],
                        [memset, ap, [trunc, i8, 0], 120],
                        [store, i64, ap, 0, lid],
                        ['store-rel', i64, ap, 40, 1],
                        ['$x3', ap, 64, 0, 72, 0],
                        [store, val, ap, 80, c_fn],
                        ['$x3', ap, 88, amsg, 96, cap_b, 104, cap_bump, 112, cap_e]
                    ],
                    [
                        'let*',
                        [
                            ['$x2', alk, ['sym-addr', "rt_actor_lock"], bkt, ['and', lid, 1023]],
                            [slot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, bkt, 3]]]]
                        ],
                        ['call-void', "rt_spin_lock", alk],
                        [store, i64, ['i64->ptr', act], 8, [load, i64, slot, 0]],
                        ['store-rel', i64, slot, 0, act],
                        ['call-void', "rt_spin_unlock", alk]
                    ],
                    [
                        '$x9',
                        [
                            tid,
                            [
                                call,
                                "rt_pal_thread_spawn_tc_lib",
                                ['sym-addr', "rt_w2p_actor_child_entry"],
                                act,
                                tc,
                                ['ptr->i64', [alloca, 8]],
                                1
                            ]
                        ],
                        [
                            '$x11',
                            ['<', tid, 0],
                            ['call-void', "rt_w2p_actor_unlink", act],
                            ['store-rel', i64, ['i64->ptr', act], 40, 0],
                            [
                                '$x9',
                                [lcur, [xchg, i64, ['i64->ptr', act], 16, 1]],
                                [
                                    while,
                                    ['and', ['!=', lcur, 0], ['!=', lcur, 1]],
                                    ['$x9', [nxt, ['$x6', lcur, 0]], ['call-void', "rt_w2p_msg_free", lcur], ['set!', lcur, nxt]]
                                ]
                            ],
                            ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
                            ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                            ['call-void', "rt_w2p_fut_drain_dead", tc],
                            ['call-void', "rt_w1s_fut_weak_unmap_tab", tc],
                            [
                                '$x9',
                                [
                                    ns0,
                                    [load, i64, ['i64->ptr', tc], 16],
                                    rb0,
                                    [load, i64, ['i64->ptr', tc], 120],
                                    rc0,
                                    [load, i64, ['i64->ptr', tc], 136]
                                ],
                                ['if', ['!=', ns0, 0], ['sys-void', munmap, ns0, nsz]],
                                ['if', ['and', ['!=', rb0, 0], ['>', rc0, 0]], ['sys-void', munmap, rb0, [shl, rc0, 3]]]
                            ],
                            ['sys-void', munmap, tc, 131072],
                            ['if', ['>', cap_b, 0], ['sys-void', munmap, cap_b, ['-', cap_e, cap_b]]],
                            ['call-void', "rt_w2p_msg_free", amsg],
                            ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                            [ret, [nil]]
                        ],
                        [
                            '$x8',
                            [
                                nid,
                                ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0],
                                raw,
                                ['or', [shl, nid, 32], ['and', lid, 4294967295]],
                                p,
                                [call, "rt_alloc", 16]
                            ],
                            ['$x3', ['i64->ptr', p], 0, 4168, 8, raw],
                            [ret, ['i64->val', ['or', p, 5]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            portable,
            [
                'let',
                [[stk, i64, [sys, mmap, 0, 2097152, 3, 34, -1, 0]]],
                [
                    '$x11',
                    ['or', ['<=', stk, 0], ['u>', stk, -4096]],
                    ['call-void', "rt_w2p_msg_free", amsg],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                    [ret, [nil]]
                ],
                [
                    '$x11',
                    ['<', [sys, mprotect, stk, 4096, 0], 0],
                    ['sys-void', munmap, stk, 2097152],
                    ['call-void', "rt_w2p_msg_free", amsg],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                    [ret, [nil]]
                ],
                [
                    '$x8',
                    [
                        semi,
                        [call, "rt_w2p_semi_sz"],
                        nsz,
                        ['if', ['u>', semi, 2097152], 2097152, semi],
                        tc,
                        [call, "rt_w2p_alloc_thread_tc", lid, 1, nsz, ['+', stk, 131072], 0, 0, 0]
                    ],
                    [
                        '$x11',
                        ['==', tc, 0],
                        ['sys-void', munmap, stk, 2097152],
                        ['call-void', "rt_w2p_msg_free", amsg],
                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                        [ret, [nil]]
                    ],
                    [
                        'let-mv',
                        [[c_fn, val], [cap_b, i64], [cap_bump, i64], [cap_e, i64]],
                        [call, "rt_w2p_copy_capture", fn, tc],
                        [
                            '$x11',
                            ['<', cap_b, 0],
                            ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
                            ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                            ['call-void', "rt_w2p_fut_drain_dead", tc],
                            ['call-void', "rt_w1s_fut_weak_unmap_tab", tc],
                            [
                                '$x9',
                                [
                                    ns0,
                                    [load, i64, ['i64->ptr', tc], 16],
                                    rb0,
                                    [load, i64, ['i64->ptr', tc], 120],
                                    rc0,
                                    [load, i64, ['i64->ptr', tc], 136]
                                ],
                                ['if', ['!=', ns0, 0], ['sys-void', munmap, ns0, nsz]],
                                ['if', ['and', ['!=', rb0, 0], ['>', rc0, 0]], ['sys-void', munmap, rb0, [shl, rc0, 3]]]
                            ],
                            ['sys-void', munmap, tc, 131072],
                            ['sys-void', munmap, stk, 2097152],
                            ['call-void', "rt_w2p_msg_free", amsg],
                            [
                                'if',
                                ['==', cap_b, -3],
                                ['call-void', "rt_gc_oom"],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_msg_err"]]
                            ],
                            [ret, [nil]]
                        ],
                        [
                            'if',
                            ['>', cap_b, 0],
                            [
                                'let',
                                [[tp, ptr, ['i64->ptr', tc]]],
                                [store, i64, tp, 40, cap_b],
                                [store, i64, tp, 48, cap_e],
                                [store, i64, tp, 56, cap_bump],
                                [store, i64, tp, 64, 0],
                                [store, i64, tp, 72, 0]
                            ]
                        ],
                        [
                            'let',
                            [[ap, ptr, ['i64->ptr', act]]],
                            [memset, ap, [trunc, i8, 0], 120],
                            [store, i64, ap, 0, lid],
                            ['store-rel', i64, ap, 40, 1],
                            ['$x3', ap, 64, stk, 72, 2097152],
                            [store, val, ap, 80, c_fn],
                            ['$x3', ap, 88, amsg, 96, cap_b, 104, cap_bump, 112, cap_e]
                        ],
                        [
                            'let*',
                            [
                                ['$x2', alk, ['sym-addr', "rt_actor_lock"], bkt, ['and', lid, 1023]],
                                [slot, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_actor_buckets"], [shl, bkt, 3]]]]
                            ],
                            ['call-void', "rt_spin_lock", alk],
                            [store, i64, ['i64->ptr', act], 8, [load, i64, slot, 0]],
                            ['store-rel', i64, slot, 0, act],
                            ['call-void', "rt_spin_unlock", alk]
                        ],
                        [
                            '$x9',
                            [
                                tid,
                                [call, "rt_pal_spawn_thread", ['sym-addr', "rt_w2p_actor_child_entry"], act, stk, 2097152, tc, 1]
                            ],
                            [
                                '$x11',
                                ['u>', tid, -4096],
                                ['call-void', "rt_w2p_actor_unlink", act],
                                ['store-rel', i64, ['i64->ptr', act], 40, 0],
                                [
                                    '$x9',
                                    [lcur, [xchg, i64, ['i64->ptr', act], 16, 1]],
                                    [
                                        while,
                                        ['and', ['!=', lcur, 0], ['!=', lcur, 1]],
                                        ['$x9', [nxt, ['$x6', lcur, 0]], ['call-void', "rt_w2p_msg_free", lcur], ['set!', lcur, nxt]]
                                    ]
                                ],
                                ['call-void', "rt_w2p_sbin_release_all_tc", tc, 1],
                                ['call-void', "rt_w1s_fut_weak_release_all", tc, 0],
                                ['call-void', "rt_w2p_fut_drain_dead", tc],
                                ['call-void', "rt_w1s_fut_weak_unmap_tab", tc],
                                [
                                    '$x9',
                                    [
                                        ns0,
                                        [load, i64, ['i64->ptr', tc], 16],
                                        rb0,
                                        [load, i64, ['i64->ptr', tc], 120],
                                        rc0,
                                        [load, i64, ['i64->ptr', tc], 136]
                                    ],
                                    ['if', ['!=', ns0, 0], ['sys-void', munmap, ns0, nsz]],
                                    ['if', ['and', ['!=', rb0, 0], ['>', rc0, 0]], ['sys-void', munmap, rb0, [shl, rc0, 3]]]
                                ],
                                ['sys-void', munmap, tc, 131072],
                                ['sys-void', munmap, stk, 2097152],
                                ['if', ['>', cap_b, 0], ['sys-void', munmap, cap_b, ['-', cap_e, cap_b]]],
                                ['call-void', "rt_w2p_msg_free", amsg],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]],
                                [ret, [nil]]
                            ],
                            [
                                '$x8',
                                [
                                    nid,
                                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0],
                                    raw,
                                    ['or', [shl, nid, 32], ['and', lid, 4294967295]],
                                    p,
                                    [call, "rt_alloc", 16]
                                ],
                                ['$x3', ['i64->ptr', p], 0, 4168, 8, raw],
                                [ret, ['i64->val', ['or', p, 5]]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]]].

%% Compact Wave 2 actor runtime routines (part 5).
% local
xa_air_rt_w2p_actor_g_5() ->
    [
        ([routine, "rt_b_spawn", [[fn, val], [args, val]], val] ++ [
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_clone_err"]], [ret, [nil]]]
            ],
            [
                '$x11',
                ['!=', [call, "rt_w2p_in_jit_call_p"], 0],
                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_jit_spawn"]],
                [ret, [nil]]
            ],
            [
                'if',
                ['!=', ['and', ['val->i64', fn], 7], 4],
                [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]
            ],
            [
                'let',
                [[cur, i64, ['val->i64', args]]],
                [
                    while,
                    ['==', ['and', cur, 7], 1],
                    ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]]
                ],
                [
                    '$x11',
                    ['!=', cur, 7],
                    ['call-void', "rt_err_expects", [data, "rt_d_w2p_spawn_list"], cur],
                    [ret, [nil]]
                ]
            ],
            ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', fn]],
            ['call-void', "rt_ext_bytes_prescan_no_host", ['val->i64', args]],
            [
                impl,
                [static, [progn]],
                [linux, ['call-void', "rt_lib_stop_check"]],
                [apple, ['call-void', "rt_lib_stop_check"]],
                [android, ['call-void', "rt_lib_stop_check"]]
            ],
            ['call-void', "rt_w2p_reap_dead_threads"],
            ['call-void', "rt_w2p_enter_multicore"],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_ok"]],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_err"]],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_down"]],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_normal"]],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_error"]],
            [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_noproc"]],
            [call, "rt_w2p_actor_ensure_self"],
            xa_air_rt_w2p_actor_g_5_s1()
        ])
    ].

%% Compact Wave 2 actor runtime routines (part 6).
% local
xa_air_rt_w2p_actor_g_6() ->
    [
        [routine, "rt_w2p_sb_cap_err_val", nil, val, ['call-void', "rt_sb_cap_err"], [ret, [nil]]],
        [routine, "rt_w2p_err_type_val", nil, val, ['call-void', "rt_err_type"], [ret, [nil]]],
        [
            routine,
            "rt_w2p_send_remote",
            [['$x7', raw_pid, dst_node], [msg, val]],
            val,
            [
                'let',
                [[peer, i64, [call, "rt_w2p_peer_lookup", dst_node]]],
                [
                    'if',
                    ['==', peer, 0],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [
                            '$x2',
                            enc,
                            [call, "rt_wire_encode", msg, 1],
                            plen,
                            ['and', [load, i64, ['i64->ptr', enc], 16], 4294967295]
                        ],
                        [hdr, ptr, [alloca, 16]],
                        [now, i64, [call, "rt_w1s_now_ns"]]
                    ],
                    [
                        '$x11',
                        ['<', now, 0],
                        ['call-void', "rt_w2p_msg_free", enc],
                        ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                        [ret, [nil]]
                    ],
                    [
                        '$x9',
                        [dl, ['+', now, 999999999]],
                        [
                            '$x12',
                            [call, "rt_w2p_tcp_lock_until", ['+', peer, 16], dl],
                            [
                                progn,
                                ['call-void', "rt_w2p_msg_free", enc],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            '$x9',
                            [fd, ['load-acq', i64, ['i64->ptr', peer], 8]],
                            [
                                '$x11',
                                ['<', fd, 0],
                                ['call-void', "rt_spin_unlock", ['+', peer, 16]],
                                ['call-void', "rt_w2p_msg_free", enc],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                                [ret, [nil]]
                            ],
                            [store, i32, hdr, 0, [trunc, i32, plen]],
                            [store, i64, hdr, 4, raw_pid],
                            [
                                '$x8',
                                [
                                    ok1,
                                    [call, "rt_w2p_tcp_write_until", fd, ['ptr->i64', hdr], 12, dl],
                                    ok2,
                                    ['$x13', ok1, [call, "rt_w2p_tcp_write_until", fd, ['+', enc, 24], plen, dl], -1]
                                ],
                                [
                                    '$x11',
                                    ['<', ok2, 0],
                                    ['store-rel', i64, ['i64->ptr', peer], 8, -1],
                                    ['sys-void', close, fd],
                                    ['call-void', "rt_spin_unlock", ['+', peer, 16]],
                                    ['call-void', "rt_w2p_msg_free", enc],
                                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_net_err"]],
                                    [ret, [nil]]
                                ],
                                ['call-void', "rt_spin_unlock", ['+', peer, 16]],
                                ['call-void', "rt_w2p_msg_free", enc],
                                [ret, msg]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_send",
            [[pid, val], [msg, val]],
            val,
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
                [tailcall, "rt_w2p_sb_cap_err_val"]
            ],
            [
                'let',
                [[wp, i64, ['val->i64', pid]]],
                [
                    '$x11',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_not_pid"]],
                    [ret, [nil]]
                ],
                [
                    'let',
                    [[raw_pid, i64, [load, i64, ['i64->ptr', ['-', wp, 5]], 8]]],
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                        ['call-void', "rt_w2p_enter_multicore"]
                    ],
                    ['$x13', ['$x6', ['+', ['tc-load', base], 264], 0], [call, "rt_w2p_actor_ensure_self"]],
                    [
                        '$x9',
                        [
                            dst_node,
                            [shr, raw_pid, 32],
                            dst_local,
                            ['and', raw_pid, 4294967295],
                            my_node,
                            ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]
                        ],
                        [
                            '$x16',
                            ['and', ['!=', dst_node, my_node], ['!=', dst_node, 0]],
                            "rt_w2p_send_remote",
                            raw_pid,
                            dst_node,
                            msg
                        ],
                        [
                            'let*',
                            [
                                [mw, i64, ['val->i64', msg]],
                                [is_fx, b1, ['==', ['and', mw, 7], 0]],
                                [is_nil, b1, ['==', mw, 7]],
                                [is_t, b1, ['==', mw, ['val->i64', ['$alien:sym:true']]]],
                                [enc, i64, 0]
                            ],
                            [
                                'if',
                                ['or', is_fx, is_nil, is_t],
                                [
                                    progn,
                                    ['set!', enc, [call, "rt_w2p_msg_alloc", 0]],
                                    ['if', ['==', enc, 0], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                                    [
                                        '$x3',
                                        ['i64->ptr', enc],
                                        16,
                                        ['if', is_t, ['or', [shl, 1, 59], 1], [shl, 1, 59]],
                                        24,
                                        ['if', is_t, 0, mw]
                                    ]
                                ],
                                ['set!', enc, [call, "rt_wire_encode", msg, 256]]
                            ],
                            [
                                'let',
                                [[act, i64, [call, "rt_w2p_actor_lookup", dst_local]]],
                                [
                                    'if',
                                    ['or', ['==', act, 0], ['==', [call, "rt_w2p_actor_send_if_alive", act, enc], 0]],
                                    ['call-void', "rt_w2p_msg_free", enc]
                                ]
                            ],
                            [ret, msg]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Compact Wave 2 actor runtime routines (part 7).
% local
xa_air_rt_w2p_actor_g_7() ->
    [[routine, "rt_w2p_recv_mbox_impl", [[dl_ns, i64]], '->', [val, i64], [
        'let',
        [[tc0, i64, ['tc-load', base]]],
        ['$x12', ['$x6', ['+', tc0, 69720], 0], ['call-void', "rt_w2p_fut_drain_dead", tc0]],
        [
            '$x9',
            [act, [load, i64, ['i64->ptr', ['+', tc0, 264]], 0], ts_i, ['ptr->i64', [alloca, 16]]],
            ['$x15', ['==', act, 0], act, [call, "rt_w2p_actor_ensure_self"]],
            [
                while,
                ['==', 1, 1],
                [
                    'let*',
                    [[ap, ptr, ['i64->ptr', act]], [m, i64, [load, i64, ap, 24]]],
                    [
                        '$x13',
                        m,
                        [
                            progn,
                            [
                                '$x12',
                                ['load-acq', i64, ap, 16],
                                [
                                    '$x9',
                                    [raw, [xchg, i64, ap, 16, 0]],
                                    [
                                        '$x12',
                                        raw,
                                        [
                                            '$x13',
                                            ['$x6', raw, 0],
                                            ['set!', m, raw],
                                            [
                                                '$x9',
                                                [rev, 0, c, raw],
                                                [
                                                    while,
                                                    ['!=', c, 0],
                                                    [
                                                        '$x9',
                                                        [nx, [load, i64, ['i64->ptr', c], 0]],
                                                        [store, i64, ['i64->ptr', c], 0, rev],
                                                        ['$x10', rev, c, c, nx]
                                                    ]
                                                ],
                                                [store, i64, ap, 24, ['$x6', rev, 0]],
                                                ['set!', m, rev]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['==', m, 0],
                                [
                                    progn,
                                    ['if', ['==', dl_ns, 0], [ret, [nil], 0]],
                                    [
                                        '$x9',
                                        [s1, ['+', [xadd, i64, ap, 32, 1], 1]],
                                        ['$x12', ['load-acq', i64, ap, 16], [progn, [xadd, i64, ap, 32, -1], [continue]]],
                                        [
                                            impl,
                                            [static, [progn]],
                                            [
                                                linux,
                                                [
                                                    '$x11',
                                                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                                                    [xadd, i64, ap, 32, -1],
                                                    ['call-void', "rt_lib_stop_check"],
                                                    [ret, [nil], 0]
                                                ]
                                            ],
                                            [
                                                apple,
                                                [
                                                    '$x11',
                                                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                                                    [xadd, i64, ap, 32, -1],
                                                    ['call-void', "rt_lib_stop_check"],
                                                    [ret, [nil], 0]
                                                ]
                                            ],
                                            [
                                                android,
                                                [
                                                    '$x11',
                                                    ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_lib_stopping"]], 0], 0],
                                                    [xadd, i64, ap, 32, -1],
                                                    ['call-void', "rt_lib_stop_check"],
                                                    [ret, [nil], 0]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['>', dl_ns, 0],
                                            [
                                                'let',
                                                [[now, i64, [call, "rt_w1s_now_ns"]]],
                                                ['$x11', ['or', ['<', now, 0], ['>=', now, dl_ns]], [xadd, i64, ap, 32, -1], [ret, [nil], 0]],
                                                [
                                                    'let*',
                                                    [
                                                        [
                                                            '$x2',
                                                            'rem',
                                                            ['-', dl_ns, now],
                                                            sec,
                                                            [udiv, 'rem', 1000000000],
                                                            nsec,
                                                            ['-', 'rem', ['*', sec, 1000000000]]
                                                        ],
                                                        [tsp, ptr, ['i64->ptr', ts_i]]
                                                    ],
                                                    ['$x3', tsp, 0, sec, 8, nsec],
                                                    ['sys-void', futex, ['+', act, 32], 128, ['and', s1, 4294967295], ts_i, 0, 0]
                                                ]
                                            ],
                                            ['sys-void', futex, ['+', act, 32], 128, ['and', s1, 4294967295], 0, 0, 0]
                                        ],
                                        [xadd, i64, ap, 32, -1]
                                    ],
                                    [continue]
                                ]
                            ]
                        ],
                        [store, i64, ap, 24, [load, i64, ['i64->ptr', m], 0]]
                    ],
                    [
                        'let',
                        [[fl, i64, [load, i64, ['i64->ptr', m], 16]]],
                        [
                            '$x12',
                            ['and', fl, [shl, 1, 59]],
                            [
                                '$x9',
                                [imm, [load, i64, ['i64->ptr', m], 24]],
                                ['call-void', "rt_w2p_msg_free", m],
                                ['$x12', ['and', fl, 1], [ret, ['$alien:sym:true'], 1], [ret, ['i64->val', imm], 1]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[tcr, i64, ['tc-load', base]]],
                        [store, i64, ['i64->ptr', ts_i], 0, ['or', m, 1]],
                        [store, i64, ['i64->ptr', ['+', tcr, 69656]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tcr, 69664]], 0, 0],
                        [store, i64, ['i64->ptr', ['+', tcr, 69672]], 0, ts_i],
                        [store, i64, ['i64->ptr', ['+', tcr, 69680]], 0, 1],
                        [store, i64, ['i64->ptr', ['+', tcr, 69688]], 0, 0]
                    ],
                    [
                        'let-mv',
                        [[mv, val], [ok, i64]],
                        [call, "rt_wire_decode", m],
                        [call, "rt_w2p_pool_rec_clear"],
                        ['call-void', "rt_w2p_msg_free", m],
                        [
                            'let',
                            [[tc1, i64, ['tc-load', base]]],
                            [
                                'if',
                                ['!=', [load, i64, ['i64->ptr', ['+', tc1, 69720]], 0], 0],
                                ['call-void', "rt_w2p_fut_drain_dead", tc1]
                            ]
                        ],
                        ['if', ['!=', ok, 0], [ret, mv, 1]]
                    ]
                ]
            ],
            [ret, [nil], 0]
        ]
    ]], [
        routine,
        "rt_b_recv",
        nil,
        val,
        [
            'if',
            ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
            [tailcall, "rt_w2p_sb_cap_err_val"]
        ],
        [
            'let',
            [[st, val, ['tc-load', 'root-stash']]],
            [
                'if',
                ['==', ['and', ['val->i64', st], 7], 1],
                [
                    'let',
                    [
                        [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 8]],
                        [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 16]]
                    ],
                    ['if', ['!=', ['and', ['val->i64', hd], 7], 1], [tailcall, "rt_w2p_err_type_val"]],
                    ['tc-store', 'root-stash', tl],
                    [ret, [load, val, ['i64->ptr', ['-', ['val->i64', hd], 1]], 8]]
                ]
            ]
        ],
        ['let-mv', [[mv, val], [ok, i64]], [call, "rt_w2p_recv_mbox_impl", -1], [ret, mv]]
    ], [
        routine,
        "rt_b_recv_timeout",
        [[ms, val]],
        '->',
        [val],
        [
            'if',
            ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
            [tailcall, "rt_w2p_sb_cap_err_val"]
        ],
        [
            'let',
            [[wm, i64, ['val->i64', ms]]],
            ['if', ['!=', ['and', wm, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
            [
                'let',
                [[st, val, ['tc-load', 'root-stash']]],
                [
                    'if',
                    ['==', ['and', ['val->i64', st], 7], 1],
                    [
                        'let*',
                        [
                            [env, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 8]],
                            [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', st], 1]], 16]]
                        ],
                        ['if', ['!=', ['and', ['val->i64', env], 7], 1], [tailcall, "rt_w2p_err_type_val"]],
                        ['tc-store', 'root-stash', tl],
                        [
                            'let*',
                            [
                                [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', env], 1]], 8]],
                                [ok_s, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_ok"]]]
                            ],
                            [ret, [call, "rt_b_cons", ok_s, hd]]
                        ]
                    ]
                ]
            ],
            [
                '$x8',
                [m, [sar, wm, 3], dl, 0],
                [
                    'if',
                    ['>', m, 0],
                    [
                        '$x9',
                        [mc, ['if', ['>', m, 4611686018427], 4611686018427, m], now, [call, "rt_w1s_now_ns"]],
                        ['$x15', ['>=', now, 0], dl, ['+', now, ['*', mc, 1000000]]]
                    ]
                ],
                [
                    'let-mv',
                    [[mv, val], [ok, i64]],
                    [call, "rt_w2p_recv_mbox_impl", dl],
                    ['if', ['==', ok, 0], [ret, [nil]]],
                    [
                        'let',
                        [[mv_keep, val, mv], [ok_s, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_ok"]]]],
                        [ret, [call, "rt_b_cons", ok_s, mv_keep]]
                    ]
                ]
            ]
        ]
    ], [
        routine,
        "rt_b_recv_stash_take",
        nil,
        val,
        [
            'if',
            ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
            [tailcall, "rt_w2p_sb_cap_err_val"]
        ],
        [
            'let',
            [[st, val, ['tc-load', 'root-stash']]],
            ['tc-store', 'root-stash', [nil]],
            [ret, ['if', ['==', ['val->i64', st], 0], [nil], st]]
        ]
    ], [
        routine,
        "rt_b_recv_stash_put",
        [[lst, val]],
        val,
        [
            'if',
            ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
            [tailcall, "rt_w2p_sb_cap_err_val"]
        ],
        [
            '$x11',
            ['!=', ['val->i64', lst], 7],
            ['if', ['!=', ['and', ['val->i64', lst], 7], 1], [tailcall, "rt_w2p_err_type_val"]],
            [
                'let',
                [[ad, i64, ['tc-load', 'arena-depth']]],
                [
                    'if',
                    ['>', ad, 0],
                    [
                        '$x9',
                        [
                            tc,
                            ['tc-load', base],
                            obj,
                            ['-', ['val->i64', lst], 1],
                            a0,
                            ['$x6', ['+', ['tc-load', base], 63424], 0],
                            cur_hp,
                            ['hp-get']
                        ],
                        [
                            'if',
                            ['and', ['u>=', obj, a0], ['u<', obj, cur_hp]],
                            [
                                'let',
                                [[top, ptr, ['i64->ptr', ['+', ['+', tc, 63424], [shl, ['-', ad, 1], 5]]]]],
                                [store, i64, top, 16, ['or', [load, i64, top, 16], 1]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        ['tc-store', 'root-stash', lst],
        [ret, [nil]]
    ]].

%% Compact Wave 2 actor runtime routines (part 8).
% local
xa_air_rt_w2p_actor_g_8() ->
    [
        [
            routine,
            "rt_b_recv_deadline",
            [[ms, val]],
            val,
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
                [tailcall, "rt_w2p_sb_cap_err_val"]
            ],
            [
                'let',
                [[wm, i64, ['val->i64', ms]]],
                ['if', ['==', wm, 7], [ret, ['i64->val', -8]]],
                ['if', ['!=', ['and', wm, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[m, i64, [sar, wm, 3]]],
                    ['if', ['<=', m, 0], [ret, ['i64->val', 0]]],
                    [
                        '$x9',
                        [mc, ['if', ['>', m, 1000000000], 1000000000, m], now, [call, "rt_w1s_now_ns"]],
                        ['if', ['<', now, 0], [ret, ['i64->val', 0]]],
                        [
                            '$x8',
                            [
                                dl,
                                ['+', now, ['*', mc, 1000000]],
                                mx,
                                1152921504606846975,
                                clamped,
                                ['if', ['u>', dl, mx], mx, dl]
                            ],
                            [ret, ['fix-word', [shl, clamped, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_recv_mbox_raw",
            [[dl, val]],
            '->',
            [val],
            [
                'if',
                ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 32], 0]],
                [tailcall, "rt_w2p_sb_cap_err_val"]
            ],
            [
                'let',
                [[wd, i64, ['val->i64', dl]]],
                ['if', ['!=', ['and', wd, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let-mv',
                    [[mv, val], [ok, i64]],
                    [call, "rt_w2p_recv_mbox_impl", [sar, wd, 3]],
                    ['if', ['==', ok, 0], [ret, [nil]]],
                    [
                        'let',
                        [[mv_keep, val, mv], [ok_s, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_ok"]]]],
                        [ret, [call, "rt_b_cons", ok_s, mv_keep]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_monitor",
            [[pid, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 32],
            [
                'let',
                [[wp, i64, ['val->i64', pid]]],
                [
                    '$x11',
                    [
                        'or',
                        ['!=', ['and', wp, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ['-', wp, 5]], 0], 248], 72]
                    ],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w2p_msg_not_pid"]],
                    [ret, [nil]]
                ],
                ['call-void', "rt_w2p_enter_multicore"],
                [
                    '$x8',
                    [
                        self_act,
                        [call, "rt_w2p_actor_ensure_self"],
                        raw_pid,
                        [load, i64, ['i64->ptr', ['-', ['val->i64', pid], 5]], 8],
                        dst_node,
                        [shr, raw_pid, 32],
                        dst_local,
                        ['and', raw_pid, 4294967295],
                        my_node,
                        ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_node_id"]], 0]
                    ],
                    [
                        'if',
                        ['or', ['==', dst_node, my_node], ['==', dst_node, 0]],
                        [
                            '$x9',
                            [target, [call, "rt_w2p_actor_lookup", dst_local]],
                            [
                                '$x12',
                                target,
                                [
                                    '$x9',
                                    [mn, [call, "rt_w2p_mon_alloc"], mlk, ['+', target, 48]],
                                    ['if', ['==', mn, 0], [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]],
                                    ['call-void', "rt_spin_lock", mlk],
                                    [
                                        '$x12',
                                        ['load-acq', i64, ['i64->ptr', target], 40],
                                        [
                                            progn,
                                            ['$x3', ['i64->ptr', mn], 0, [load, i64, ['i64->ptr', self_act], 0], 8, ['$x6', target, 56]],
                                            [store, i64, ['i64->ptr', target], 56, mn],
                                            ['call-void', "rt_spin_unlock", mlk],
                                            [ret, ['$alien:sym:true']]
                                        ]
                                    ],
                                    ['call-void', "rt_spin_unlock", mlk],
                                    ['call-void', "rt_w2p_mon_free", mn]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [np, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_noproc"]]],
                            [dn, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w2p_sym_down"]]],
                            [msg_val, val, [call, "rt_b_cons", dn, [call, "rt_b_cons", pid, [call, "rt_b_cons", np, [nil]]]]],
                            [enc, i64, [call, "rt_wire_encode", msg_val, 0]]
                        ],
                        ['call-void', "rt_w2p_actor_push_msg", self_act, enc],
                        [ret, ['$alien:sym:true']]
                    ]
                ]
            ]
        ]
    ].

%% Compact Wave 2 symbol sweep routines (part 1).
% local
xa_air_rt_w2p_sweep_g_1() ->
    [
        [
            routine,
            "rt_w2p_sym_young",
            [[bkt, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [
                    wa,
                    [
                        '$x40',
                        [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0],
                        131072,
                        [shl, [shr, bkt, 6], 3]
                    ]
                ],
                [store, i64, ['i64->ptr', wa], 0, ['$x20', ['$x6', wa, 0], 1, ['and', bkt, 63]]],
                ['tc-store', 'weak-sym-dirty', ['or', ['tc-load', 'weak-sym-dirty'], 1]]
            ]
        ],
        [
            routine,
            "rt_w2p_sym_young_clear",
            nil,
            '->',
            nil,
            [attrs, noguard],
            ['tc-store', 'weak-sym-dirty', 0],
            [
                'let',
                [[bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                ['$x12', bkts, [memset, ['i64->ptr', ['+', bkts, 131072]], [trunc, i8, 0], 2048]]
            ]
        ],
        [
            routine,
            "rt_w2p_sym_sweep_chain",
            [['$x7', bp, ns, nsz, os, osz]],
            i64,
            [
                '$x9',
                [scur, [load, i64, ['i64->ptr', bp], 0], pa, bp, any_surv, 0],
                [
                    while,
                    ['!=', scur, 0],
                    [
                        'let',
                        [[snxt, i64, [load, i64, ['i64->ptr', ['+', scur, 24]], 0]]],
                        [
                            'if',
                            ['or', ['u<', ['-', scur, ns], nsz], ['u<', ['-', scur, os], osz]],
                            [
                                'let',
                                [[hdr, i64, [load, i64, ['i64->ptr', scur], 0]]],
                                [
                                    'if',
                                    ['!=', ['and', hdr, 1], 0],
                                    [
                                        'let',
                                        [[moved, i64, ['-', hdr, 1]]],
                                        [store, i64, ['i64->ptr', pa], 0, moved],
                                        [store, i64, ['i64->ptr', ['+', moved, 24]], 0, snxt],
                                        ['set!', pa, ['+', moved, 24]],
                                        ['set!', any_surv, 1]
                                    ],
                                    [
                                        'let',
                                        [[wsp, ptr, ['i64->ptr', ['sym-addr', "rt_weak_swept"]]]],
                                        [store, i64, ['i64->ptr', pa], 0, snxt],
                                        [store, i64, wsp, 0, ['+', [load, i64, wsp, 0], 1]]
                                    ]
                                ]
                            ],
                            ['set!', pa, ['+', scur, 24]]
                        ],
                        ['set!', scur, snxt]
                    ]
                ],
                [ret, any_surv]
            ]
        ],
        [
            routine,
            "rt_w2p_sym_sweep_table",
            [['$x7', ns, nsz, os, osz, is_maj]],
            i64,
            [
                '$x8',
                [
                    bkts,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0],
                    bm,
                    ['+', bkts, 131072],
                    keep,
                    ['if', ['==', ['tc-load', 'old-start'], 0], 1, 0],
                    any_surv,
                    0,
                    w,
                    0
                ],
                ['$x11', ['!=', is_maj, 0], [memset, ['i64->ptr', bm], [trunc, i8, 0], 2048], [ret, 0]],
                [
                    while,
                    ['<', w, 256],
                    [
                        '$x8',
                        [wa, ['+', bm, [shl, w, 3]], bits, ['$x6', wa, 0], left, 0],
                        [
                            '$x12',
                            bits,
                            [
                                progn,
                                [
                                    while,
                                    ['!=', bits, 0],
                                    [
                                        '$x9',
                                        [b, [ctz, bits]],
                                        [
                                            '$x12',
                                            [call, "rt_w2p_sym_sweep_chain", ['+', bkts, [shl, ['+', [shl, w, 6], b], 3]], ns, nsz, os, osz],
                                            [progn, ['set!', any_surv, 1], ['$x12', keep, ['set!', left, ['$x20', left, 1, b]]]]
                                        ],
                                        ['set!', bits, ['and', bits, ['-', bits, 1]]]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', wa], 0, left]
                            ]
                        ]
                    ],
                    ['set!', w, ['+', w, 1]]
                ],
                [ret, any_surv]
            ]
        ]
    ].

%% Compact Wave 2 single-threaded symbol routines (part 1).
% local
xa_air_rt_w2p_stsym_g_1() ->
    [
        [
            routine,
            "rt_st_sym_hash",
            [['$x7', buf, n]],
            i64,
            [
                'let',
                [[h, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]], [i, i64, 0]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], i]]],
                            [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                        ],
                        ['set!', h, ['*', ['xor', h, c], 1099511628211]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, ['xor', h, [shr, h, 33]]]
            ]
        ],
        [
            routine,
            "rt_st_intern_probe",
            [['$x7', cur_in, buf, n, h, ci]],
            val,
            [
                '$x9',
                [cur, cur_in],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', cur], 16], h],
                        [
                            '$x8',
                            [nm, ['-', [load, i64, ['i64->ptr', cur], 8], 2], nlen, [load, i64, ['i64->ptr', nm], 8]],
                            [
                                'if',
                                ['==', nlen, n],
                                [
                                    '$x9',
                                    [k, 0, eqp, 1],
                                    [
                                        while,
                                        ['<', k, n],
                                        [
                                            '$x8',
                                            [
                                                c0,
                                                [zext, i64, [load, i8, ['i64->ptr', buf], k]],
                                                c,
                                                ['if', ['and', ['!=', ci, 0], ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]
                                            ],
                                            [
                                                'if',
                                                ['!=', c, [zext, i64, [load, i8, ['i64->ptr', ['+', nm, 16]], k]]],
                                                [progn, ['set!', eqp, 0], [break]]
                                            ]
                                        ],
                                        ['set!', k, ['+', k, 1]]
                                    ],
                                    ['if', ['!=', eqp, 0], [ret, ['i64->val', ['or', cur, 3]]]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', cur, [load, i64, ['i64->ptr', cur], 24]]
                ],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_st_intern_str",
            [[n, i64]],
            '->',
            [val],
            ['if', ['==', ['tc-load', 'arena-depth'], 0], [tailcall, "rt_str_alloc", n]],
            [
                'let*',
                [
                    ['$x2', sz, ['and', ['+', ['+', n, 16], 8], -8], p, [call, "rt_old_alloc", sz]],
                    [pp, ptr, ['i64->ptr', p]]
                ],
                ['$x3', pp, 0, ['or', [shl, sz, 8], 16], 8, n, ['-', sz, 8], 0],
                [ret, ['i64->val', ['or', p, 2]]]
            ]
        ],
        [
            routine,
            "rt_st_intern_link",
            [[nm, val], [h, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [
                        '$x2',
                        in_ar,
                        ['if', ['!=', ['tc-load', 'arena-depth'], 0], 1, 0],
                        p,
                        ['if', ['!=', in_ar, 0], [call, "rt_old_alloc", 32], [call, "rt_alloc", 32]]
                    ],
                    [pp, ptr, ['i64->ptr', p]],
                    [
                        '$x2',
                        bkt,
                        ['and', h, 16383],
                        slot_a,
                        ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, bkt, 3]],
                        head,
                        [load, i64, ['i64->ptr', slot_a], 0]
                    ]
                ],
                [store, i64, pp, 0, 8216],
                [store, val, pp, 8, nm],
                ['$x3', pp, 16, h, 24, head],
                [store, i64, ['i64->ptr', slot_a], 0, p],
                [
                    'if',
                    ['!=', in_ar, 0],
                    ['tc-store', 'weak-sym-dirty', ['or', ['tc-load', 'weak-sym-dirty'], 2]],
                    ['call-void', "rt_w2p_sym_young", bkt]
                ],
                [ret, ['i64->val', ['or', p, 3]]]
            ]
        ],
        [
            routine,
            "rt_st_intern_buf_ptr",
            [['$x7', buf, n]],
            '->',
            [val],
            [
                'if',
                ['<=', n, 512],
                [
                    '$x9',
                    [
                        tmp_i,
                        ['ptr->i64', [alloca, 512]],
                        h,
                        [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0],
                        i,
                        0
                    ],
                    [
                        while,
                        ['<', i, n],
                        [
                            '$x8',
                            [
                                c0,
                                [zext, i64, [load, i8, ['i64->ptr', buf], i]],
                                c,
                                ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]
                            ],
                            ['$x4', ['i64->ptr', tmp_i], i, c],
                            ['set!', h, ['*', ['xor', h, c], 1099511628211]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    ['set!', h, ['xor', h, [shr, h, 33]]],
                    [
                        '$x8',
                        [
                            bkts,
                            [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0],
                            bkt,
                            ['and', h, 16383],
                            slot_a,
                            ['+', bkts, [shl, bkt, 3]],
                            head,
                            [load, i64, ['i64->ptr', slot_a], 0]
                        ],
                        [
                            'if',
                            ['!=', head, 0],
                            [
                                'let',
                                [[hit, val, [call, "rt_st_intern_probe", head, tmp_i, n, h, 0]]],
                                ['if', ['!=', ['val->i64', hit], 7], [ret, hit]]
                            ]
                        ],
                        [
                            '$x16',
                            ['==', n, 0],
                            "rt_st_intern_link",
                            [load, val, ['i64->ptr', ['sym-addr', "rt_val_empty_str"]], 0],
                            h
                        ],
                        [
                            '$x13',
                            ['tc-load', 'arena-depth'],
                            [
                                '$x8',
                                [ssz, ['and', ['+', n, 24], -8], hp, ['hp-get'], 'end', ['$x40', hp, ssz, 32]],
                                [
                                    'if',
                                    ['and', ['u>=', 'end', hp], ['u<=', 'end', ['hl-get']]],
                                    [
                                        'let*',
                                        [
                                            [sp, ptr, ['i64->ptr', hp]],
                                            [yp, i64, ['+', hp, ssz]],
                                            [ypp, ptr, ['i64->ptr', yp]],
                                            [wa, i64, ['+', ['+', bkts, 131072], [shl, [shr, bkt, 6], 3]]]
                                        ],
                                        ['hp-set', 'end'],
                                        ['$x3', sp, 0, ['$x28', ssz, 8, 16], 8, n, ['-', ssz, 8], 0],
                                        [memcpy, ['ptr+', sp, 16], ['i64->ptr', tmp_i], n],
                                        ['$x3', ypp, 0, 8216, 8, ['or', hp, 2], 16, h, 24, head],
                                        [store, i64, ['i64->ptr', slot_a], 0, yp],
                                        [store, i64, ['i64->ptr', wa], 0, ['$x20', ['$x6', wa, 0], 1, ['and', bkt, 63]]],
                                        ['tc-store', 'weak-sym-dirty', ['or', ['tc-load', 'weak-sym-dirty'], 1]],
                                        [ret, ['i64->val', ['or', yp, 3]]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[nm, val, [call, "rt_st_intern_str", n]]],
                            [memcpy, ['i64->ptr', ['+', ['-', ['val->i64', nm], 2], 16]], ['i64->ptr', tmp_i], n],
                            [tailcall, "rt_st_intern_link", nm, h]
                        ]
                    ]
                ]
            ],
            [
                '$x8',
                [
                    h,
                    [call, "rt_st_sym_hash", buf, n],
                    bkts,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0],
                    head,
                    [load, i64, ['i64->ptr', ['+', bkts, [shl, ['and', h, 16383], 3]]], 0]
                ],
                [
                    'if',
                    ['!=', head, 0],
                    [
                        'let',
                        [[hit, val, [call, "rt_st_intern_probe", head, buf, n, h, 1]]],
                        ['if', ['!=', ['val->i64', hit], 7], [ret, hit]]
                    ]
                ],
                [
                    'let',
                    [[nm, val, [call, "rt_st_intern_str", n]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, n],
                        [
                            'let*',
                            [
                                [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], i]]],
                                [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                            ],
                            [store, i8, ['i64->ptr', ['+', ['-', ['val->i64', nm], 2], 16]], i, [trunc, i8, c]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [tailcall, "rt_st_intern_link", nm, h]
                ]
            ]
        ]
    ].

%% Compact Wave 2 single-threaded symbol routines (part 2).
% local
xa_air_rt_w2p_stsym_g_2() ->
    [
        [
            routine,
            "rt_st_string_to_symbol",
            [[s, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    ['$x16', ['<=', slen, 512], "rt_st_intern_buf_ptr", ['+', ['-', ws, 2], 16], slen],
                    [
                        '$x8',
                        [
                            h,
                            [call, "rt_st_sym_hash", ['+', ['-', ws, 2], 16], slen],
                            bkts,
                            [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0],
                            head,
                            [load, i64, ['i64->ptr', ['+', bkts, [shl, ['and', h, 16383], 3]]], 0]
                        ],
                        [
                            'if',
                            ['!=', head, 0],
                            [
                                'let',
                                [[hit, val, [call, "rt_st_intern_probe", head, ['+', ['-', ws, 2], 16], slen, h, 1]]],
                                ['if', ['!=', ['val->i64', hit], 7], [ret, hit]]
                            ]
                        ],
                        [
                            'let',
                            [[nm, val, [call, "rt_st_intern_str", slen]], [i, i64, 0]],
                            [
                                'let',
                                [
                                    [src, i64, ['+', ['-', ['val->i64', s], 2], 16]],
                                    [dst, i64, ['+', ['-', ['val->i64', nm], 2], 16]]
                                ],
                                [
                                    while,
                                    ['<', i, slen],
                                    [
                                        'let*',
                                        [
                                            [c0, i64, [zext, i64, [load, i8, ['i64->ptr', src], i]]],
                                            [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                                        ],
                                        [store, i8, ['i64->ptr', dst], i, [trunc, i8, c]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_st_intern_link", nm, h]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Raw compact actor routine group for w2_par.
% local
xa_air_rt_w2p_actor_raw() ->
    (xa_air_rt_w2p_actor_g_1() ++ (xa_air_rt_w2p_actor_g_2() ++ (xa_air_rt_w2p_actor_g_3() ++ (xa_air_rt_w2p_actor_g_4() ++ (xa_air_rt_w2p_actor_g_5() ++ (xa_air_rt_w2p_actor_g_6() ++ (xa_air_rt_w2p_actor_g_7() ++ xa_air_rt_w2p_actor_g_8()))))))).

%% Raw compact symbol sweep routine group for w2_par.
% local
xa_air_rt_w2p_sweep_raw() ->
    xa_air_rt_w2p_sweep_g_1().

%% Raw compact single-threaded symbol routine group for w2_par.
% local
xa_air_rt_w2p_stsym_raw() ->
    (xa_air_rt_w2p_stsym_g_1() ++ xa_air_rt_w2p_stsym_g_2()).

%% Public export returning Wave 2 actor Alien-S v2 routines (eagerly expanded).
xa_air_rt_w2p_actor_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_actor_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Public export returning Wave 2 symbol sweep Alien-S v2 routines (eagerly expanded).
xa_air_rt_w2p_sym_sweep_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_sweep_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Assemble compact single-threaded symbol interner routines (eagerly expanded).
% local
xa_air_rt_w2p_st_sym_core() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_stsym_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Public export concatenating all Wave 2 Parallel Alien-S v2 routines across the 4 shards
%% in exact template order.
xa_air_rt_w2p_routines() ->
    xa_air_rt_w2p_concat(
        [
            xa_air_rt_w2p_lock_codec_routines(),
            xa_air_rt_w2p_xfer_routines(),
            xa_air_rt_w2p_sym_routines(),
            xa_air_rt_w2p_pool_routines(),
            xa_air_rt_w2p_actor_routines(),
            xa_air_rt_w2p_tcp_routines(),
            xa_air_rt_w2p_pool_grow_routines(),
            xa_air_rt_w2p_sym_sweep_routines(),
            xa_air_rt_w2p_st_sym_core()
        ]
    ).

%% Lazy Wave 2 Parallel routine aggregator keeping lock/xfer/pool/actor/tcp/grow/sweep/stsym bodies unexpanded until reachable.
xa_air_rt_w2p_routines_lazy() ->
    xa_air_rt_w2p_concat(
        [
            xa_air_rt_w2p_lock_codec_routines_lazy(),
            xa_air_rt_w2p_xfer_routines_lazy(),
            xa_air_rt_w2p_sym_routines(),
            xa_air_rt_w2p_pool_routines_lazy(),
            xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_actor_raw(), w2p, nil, nil),
            xa_air_rt_w2p_tcp_routines_lazy(),
            xa_air_rt_w2p_pool_grow_routines_lazy(),
            xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_sweep_raw(), w2p, nil, nil),
            xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_stsym_raw(), w2p, nil, nil)
        ]
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

