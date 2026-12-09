% [Alien pure view (erlang) | 6 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_hmac_data/0, xa_air_rt_w1d_hmac_routines/0]).

%% Static error string for invalid midstate lengths passed to `bytes-hmac-sha256-mac`.
xa_air_rt_w1d_hmac_data() ->
    [[data, "rt_d_hmac_sha256_bad_st", "string", "bytes-hmac-sha256-mac: state must be 64 bytes\n"]].

%% Precompute 64-byte opaque HMAC-SHA256 midstate `ipad_st[32] || opad_st[32]` into `out_obj + 16`, wiping scratch.
% local
xa_air_rt_w1d_hmac_init_raw_routine() ->
    [
        [
            routine,
            "rt_w1d_hmac_sha256_init_raw",
            [[kp, i64], [klen, i64], [out_obj, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [scratch, ptr, [alloca, 128]],
                    [opad, ptr, ['ptr+', scratch, 64]],
                    [shani, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]]
                ],
                [
                    'if',
                    ['==', klen, 32],
                    [
                        'let*',
                        [
                            [kptr, ptr, ['i64->ptr', kp]],
                            [k0, i64, [load, i64, kptr, 0]],
                            [k1, i64, [load, i64, kptr, 8]],
                            [k2, i64, [load, i64, kptr, 16]],
                            [k3, i64, [load, i64, kptr, 24]],
                            [hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]],
                            [ip16, [vec, i8, 16], [vload, [vec, i8, 16], hcp, 0]],
                            [op16, [vec, i8, 16], [vload, [vec, i8, 16], hcp, 16]]
                        ],
                        [store, i64, scratch, 0, ['xor', k0, 3906369333256140342]],
                        [store, i64, scratch, 8, ['xor', k1, 3906369333256140342]],
                        [store, i64, scratch, 16, ['xor', k2, 3906369333256140342]],
                        [store, i64, scratch, 24, ['xor', k3, 3906369333256140342]],
                        [vstore, [vec, i8, 16], scratch, 32, ip16],
                        [vstore, [vec, i8, 16], scratch, 48, ip16],
                        [store, i64, scratch, 64, ['xor', k0, 6655295901103053916]],
                        [store, i64, scratch, 72, ['xor', k1, 6655295901103053916]],
                        [store, i64, scratch, 80, ['xor', k2, 6655295901103053916]],
                        [store, i64, scratch, 88, ['xor', k3, 6655295901103053916]],
                        [vstore, [vec, i8, 16], scratch, 96, op16],
                        [vstore, [vec, i8, 16], scratch, 112, op16]
                    ],
                    [
                        'if',
                        ['>', klen, 64],
                        [
                            progn,
                            ['call-void', "rt_sha256_raw", kp, klen, ['ptr->i64', scratch]],
                            [
                                'let*',
                                [
                                    [k0, i64, [load, i64, scratch, 0]],
                                    [k1, i64, [load, i64, scratch, 8]],
                                    [k2, i64, [load, i64, scratch, 16]],
                                    [k3, i64, [load, i64, scratch, 24]],
                                    [hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]],
                                    [ip16, [vec, i8, 16], [vload, [vec, i8, 16], hcp, 0]],
                                    [op16, [vec, i8, 16], [vload, [vec, i8, 16], hcp, 16]]
                                ],
                                [store, i64, scratch, 0, ['xor', k0, 3906369333256140342]],
                                [store, i64, scratch, 8, ['xor', k1, 3906369333256140342]],
                                [store, i64, scratch, 16, ['xor', k2, 3906369333256140342]],
                                [store, i64, scratch, 24, ['xor', k3, 3906369333256140342]],
                                [vstore, [vec, i8, 16], scratch, 32, ip16],
                                [vstore, [vec, i8, 16], scratch, 48, ip16],
                                [store, i64, scratch, 64, ['xor', k0, 6655295901103053916]],
                                [store, i64, scratch, 72, ['xor', k1, 6655295901103053916]],
                                [store, i64, scratch, 80, ['xor', k2, 6655295901103053916]],
                                [store, i64, scratch, 88, ['xor', k3, 6655295901103053916]],
                                [vstore, [vec, i8, 16], scratch, 96, op16],
                                [vstore, [vec, i8, 16], scratch, 112, op16]
                            ]
                        ],
                        [
                            'let',
                            [[kptr, ptr, ['i64->ptr', kp]], [i, i64, 0]],
                            [store, i64, scratch, 0, 0],
                            [store, i64, scratch, 8, 0],
                            [store, i64, scratch, 16, 0],
                            [store, i64, scratch, 24, 0],
                            [store, i64, scratch, 32, 0],
                            [store, i64, scratch, 40, 0],
                            [store, i64, scratch, 48, 0],
                            [store, i64, scratch, 56, 0],
                            [
                                while,
                                ['<=', ['+', i, 8], klen],
                                [store, i64, scratch, i, [load, i64, kptr, i]],
                                ['set!', i, ['+', i, 8]]
                            ],
                            [while, ['<', i, klen], [store, i8, scratch, i, [load, i8, kptr, i]], ['set!', i, ['+', i, 1]]],
                            [
                                'let',
                                [[j, i64, 0]],
                                [
                                    while,
                                    ['<', j, 8],
                                    [
                                        'let',
                                        [[kw, i64, [loadx, i64, scratch, j, 8, 0]]],
                                        [storex, i64, scratch, j, 8, 0, ['xor', kw, 3906369333256140342]],
                                        [storex, i64, opad, j, 8, 0, ['xor', kw, 6655295901103053916]]
                                    ],
                                    ['set!', j, ['+', j, 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [h0p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]]],
                        [h0a, [vec, i8, 16], [vload, [vec, i8, 16], h0p, 0]],
                        [h0b, [vec, i8, 16], [vload, [vec, i8, 16], h0p, 16]],
                        [op, ptr, ['i64->ptr', ['+', out_obj, 16]]]
                    ],
                    [vstore, [vec, i8, 16], op, 0, h0a],
                    [vstore, [vec, i8, 16], op, 16, h0b],
                    [vstore, [vec, i8, 16], op, 32, h0a],
                    [vstore, [vec, i8, 16], op, 48, h0b],
                    [
                        'if',
                        ['!=', shani, 0],
                        [
                            progn,
                            ['call-void', "rt_sha256_blocks_shani", op, ['ptr->i64', scratch], 1],
                            ['call-void', "rt_sha256_blocks_shani", ['ptr+', op, 32], ['+', ['ptr->i64', scratch], 64], 1]
                        ],
                        [
                            progn,
                            ['call-void', "rt_w1d_sha256_block_scalar", op, ['ptr->i64', scratch]],
                            ['call-void', "rt_w1d_sha256_block_scalar", ['ptr+', op, 32], ['+', ['ptr->i64', scratch], 64]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[base, i64, ['ptr->i64', scratch]], [wi, i64, 0]],
                    [
                        while,
                        ['<', wi, 128],
                        ['store-rel', i64, ['i64->ptr', ['+', base, wi]], 0, 0],
                        ['set!', wi, ['+', wi, 8]]
                    ]
                ],
                [fence],
                [ret, ['i64->val', ['or', out_obj, 2]]]
            ]
        ]
    ].

%% Frameless tailcall entrypoint `bytes-hmac-sha256-init(key) -> str(64)` plus GC-safe slow/sandbox helper.
% local
xa_air_rt_w1d_hmac_init_builtin() ->
    [
        [
            routine,
            "rt_w1d_hmac_sha256_init_slow",
            [[key, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    'let*',
                    [
                        [klen0, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', key], 2]], 8]],
                        [kcost, i64, [select, ['>', klen0, 64], klen0, 0]]
                    ],
                    ['call-void', "rt_w1d_sb_charge", ['+', 2, [shr, kcost, 6]]]
                ]
            ],
            [
                'let*',
                [
                    [out, val, [call, "rt_str_alloc", 64]],
                    [ok, i64, ['-', ['val->i64', key], 2]],
                    [klen, i64, [load, i64, ['i64->ptr', ok], 8]],
                    [oo, i64, ['-', ['val->i64', out], 2]]
                ],
                [tailcall, "rt_w1d_hmac_sha256_init_raw", ['+', ok, 16], klen, oo]
            ]
        ],
        [
            routine,
            "rt_b_bytes_hmac_sha256_init",
            [[key, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wk, i64, ['val->i64', key]]],
                ['if', ['!=', ['and', wk, 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                [
                    'let*',
                    [[hp0, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', hp0, 88]]],
                    [
                        'if',
                        [
                            'or',
                            ['==', ['tc-load', sandbox], 2],
                            ['!=', ['tc-load', 'arena-depth'], 0],
                            ['u<', nxt, hp0],
                            ['u>', nxt, lim]
                        ],
                        [tailcall, "rt_w1d_hmac_sha256_init_slow", key]
                    ],
                    ['hp-set', nxt],
                    [
                        'let*',
                        [
                            [op, ptr, ['i64->ptr', hp0]],
                            [ok, i64, ['-', wk, 2]],
                            [klen, i64, [load, i64, ['i64->ptr', ok], 8]]
                        ],
                        [store, i64, op, 0, 22544],
                        [store, i64, op, 8, 64],
                        [store, i64, op, 80, 0],
                        [tailcall, "rt_w1d_hmac_sha256_init_raw", ['+', ok, 16], klen, hp0]
                    ]
                ]
            ]
        ]
    ].

%% Compute 32-byte HMAC-SHA256 tag from precomputed 64-byte midstate `stp` into `out_obj + 16`, wiping scratch.
% local
xa_air_rt_w1d_hmac_mac_raw_routine() ->
    [
        [
            routine,
            "rt_w1d_hmac_sha256_mac_raw",
            [[stp, i64], [mp, i64], [mlen, i64], [out_obj, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [scratch, ptr, [alloca, 160]],
                    [mblk, ptr, ['ptr+', scratch, 32]],
                    [sptr, ptr, ['i64->ptr', stp]],
                    [shani, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]],
                    [pos, i64, 0]
                ],
                [vstore, [vec, i8, 16], scratch, 0, [vload, [vec, i8, 16], sptr, 0]],
                [vstore, [vec, i8, 16], scratch, 16, [vload, [vec, i8, 16], sptr, 16]],
                [
                    'if',
                    ['>=', mlen, 64],
                    [
                        'let',
                        [[nblks, i64, [shr, mlen, 6]]],
                        [
                            'if',
                            ['!=', shani, 0],
                            [progn, ['call-void', "rt_sha256_blocks_shani", scratch, mp, nblks], ['set!', pos, [shl, nblks, 6]]],
                            [
                                'let',
                                [[end_p, i64, [shl, nblks, 6]]],
                                [
                                    while,
                                    ['<', pos, end_p],
                                    ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', mp, pos]],
                                    ['set!', pos, ['+', pos, 64]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [['rem', i64, ['-', mlen, pos]], [mptr, ptr, ['i64->ptr', ['+', mp, pos]]]],
                    [
                        'if',
                        ['>=', 'rem', 56],
                        [
                            progn,
                            [store, i64, mblk, 0, [load, i64, mptr, 0]],
                            [store, i64, mblk, 8, [load, i64, mptr, 8]],
                            [store, i64, mblk, 16, [load, i64, mptr, 16]],
                            [store, i64, mblk, 24, [load, i64, mptr, 24]],
                            [store, i64, mblk, 32, [load, i64, mptr, 32]],
                            [store, i64, mblk, 40, [load, i64, mptr, 40]],
                            [store, i64, mblk, 48, [load, i64, mptr, 48]],
                            [store, i64, mblk, 56, 0],
                            [
                                'let',
                                [[i, i64, 56]],
                                [while, ['<', i, 'rem'], [store, i8, mblk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]]
                            ],
                            [store, i8, mblk, 'rem', [trunc, i8, 128]],
                            [store, i64, mblk, 64, 0],
                            [store, i64, mblk, 72, 0],
                            [store, i64, mblk, 80, 0],
                            [store, i64, mblk, 88, 0],
                            [store, i64, mblk, 96, 0],
                            [store, i64, mblk, 104, 0],
                            [store, i64, mblk, 112, 0],
                            [store, i64, mblk, 120, [bswap64, [shl, ['+', 64, mlen], 3]]],
                            [
                                'if',
                                ['!=', shani, 0],
                                ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 32], 2],
                                [
                                    progn,
                                    ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 32]],
                                    ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 96]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<=', ['+', i, 8], 'rem'],
                                [store, i64, mblk, i, [load, i64, mptr, i]],
                                ['set!', i, ['+', i, 8]]
                            ],
                            ['let', [[z, i64, i]], [while, ['<', z, 56], [store, i64, mblk, z, 0], ['set!', z, ['+', z, 8]]]],
                            [while, ['<', i, 'rem'], [store, i8, mblk, i, [load, i8, mptr, i]], ['set!', i, ['+', i, 1]]],
                            [store, i8, mblk, 'rem', [trunc, i8, 128]],
                            [store, i64, mblk, 56, [bswap64, [shl, ['+', 64, mlen], 3]]],
                            [
                                'if',
                                ['!=', shani, 0],
                                ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 32], 1],
                                ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 32]]
                            ]
                        ]
                    ]
                ],
                [store, i32, scratch, 32, [bswap32, [load, i32, scratch, 0]]],
                [store, i32, scratch, 36, [bswap32, [load, i32, scratch, 4]]],
                [store, i32, scratch, 40, [bswap32, [load, i32, scratch, 8]]],
                [store, i32, scratch, 44, [bswap32, [load, i32, scratch, 12]]],
                [store, i32, scratch, 48, [bswap32, [load, i32, scratch, 16]]],
                [store, i32, scratch, 52, [bswap32, [load, i32, scratch, 20]]],
                [store, i32, scratch, 56, [bswap32, [load, i32, scratch, 24]]],
                [store, i32, scratch, 60, [bswap32, [load, i32, scratch, 28]]],
                [
                    'let',
                    [[hcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_hmac_consts"]]]]],
                    [vstore, [vec, i8, 16], scratch, 64, [vload, [vec, i8, 16], hcp, 32]],
                    [vstore, [vec, i8, 16], scratch, 80, [vload, [vec, i8, 16], hcp, 48]]
                ],
                [vstore, [vec, i8, 16], scratch, 0, [vload, [vec, i8, 16], sptr, 32]],
                [vstore, [vec, i8, 16], scratch, 16, [vload, [vec, i8, 16], sptr, 48]],
                [
                    'if',
                    ['!=', shani, 0],
                    ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 32], 1],
                    ['call-void', "rt_w1d_sha256_block_scalar", scratch, ['+', ['ptr->i64', scratch], 32]]
                ],
                [
                    'let',
                    [[op, ptr, ['i64->ptr', ['+', out_obj, 16]]]],
                    [store, i32, op, 0, [bswap32, [load, i32, scratch, 0]]],
                    [store, i32, op, 4, [bswap32, [load, i32, scratch, 4]]],
                    [store, i32, op, 8, [bswap32, [load, i32, scratch, 8]]],
                    [store, i32, op, 12, [bswap32, [load, i32, scratch, 12]]],
                    [store, i32, op, 16, [bswap32, [load, i32, scratch, 16]]],
                    [store, i32, op, 20, [bswap32, [load, i32, scratch, 20]]],
                    [store, i32, op, 24, [bswap32, [load, i32, scratch, 24]]],
                    [store, i32, op, 28, [bswap32, [load, i32, scratch, 28]]]
                ],
                [
                    'let',
                    [[base, i64, ['ptr->i64', scratch]], [wi, i64, 0]],
                    [
                        while,
                        ['<', wi, 160],
                        ['store-rel', i64, ['i64->ptr', ['+', base, wi]], 0, 0],
                        ['set!', wi, ['+', wi, 8]]
                    ]
                ],
                [fence],
                [ret, ['i64->val', ['or', out_obj, 2]]]
            ]
        ]
    ].

%% Frameless tailcall entrypoint `bytes-hmac-sha256-mac(state64, msg) -> str(32)` plus error and GC-safe slow helpers.
% local
xa_air_rt_w1d_hmac_mac_builtin() ->
    [
        [
            routine,
            "rt_w1d_hmac_sha256_bad_st",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_fatal_str", [data, "rt_d_hmac_sha256_bad_st"]],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_hmac_sha256_mac_slow",
            [[state64, val], [msg, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    'call-void',
                    "rt_w1d_sb_charge",
                    ['+', 2, [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', msg], 2]], 8], 6]]
                ]
            ],
            [
                'let*',
                [
                    [out, val, [call, "rt_str_alloc", 32]],
                    [os, i64, ['-', ['val->i64', state64], 2]],
                    [om, i64, ['-', ['val->i64', msg], 2]],
                    [mlen, i64, [load, i64, ['i64->ptr', om], 8]],
                    [oo, i64, ['-', ['val->i64', out], 2]]
                ],
                [tailcall, "rt_w1d_hmac_sha256_mac_raw", ['+', os, 16], ['+', om, 16], mlen, oo]
            ]
        ],
        [
            routine,
            "rt_b_bytes_hmac_sha256_mac",
            [[state64, val], [msg, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', state64]], [wm, i64, ['val->i64', msg]]],
                [
                    'if',
                    ['or', ['!=', ['and', ws, 7], 2], ['!=', ['and', wm, 7], 2]],
                    [tailcall, "rt_w1d_err_not_str_val"]
                ],
                [
                    'let',
                    [[os0, i64, ['-', ws, 2]], [om0, i64, ['-', wm, 2]]],
                    ['if', ['!=', [load, i64, ['i64->ptr', os0], 8], 64], [tailcall, "rt_w1d_hmac_sha256_bad_st"]],
                    [
                        'let*',
                        [[hp0, i64, ['hp-get']], [lim, i64, ['hl-get']], [nxt, i64, ['+', hp0, 56]]],
                        [
                            'if',
                            [
                                'or',
                                ['==', ['tc-load', sandbox], 2],
                                ['!=', ['tc-load', 'arena-depth'], 0],
                                ['u<', nxt, hp0],
                                ['u>', nxt, lim]
                            ],
                            [tailcall, "rt_w1d_hmac_sha256_mac_slow", state64, msg]
                        ],
                        ['hp-set', nxt],
                        [
                            'let',
                            [[op, ptr, ['i64->ptr', hp0]], [mlen0, i64, [load, i64, ['i64->ptr', om0], 8]]],
                            [store, i64, op, 0, 14352],
                            [store, i64, op, 8, 32],
                            [store, i64, op, 48, 0],
                            [tailcall, "rt_w1d_hmac_sha256_mac_raw", ['+', os0, 16], ['+', om0, 16], mlen0, hp0]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Complete keyed HMAC-SHA256 midstate routine list merged into `xa-air-rt-w1d-routines`.
xa_air_rt_w1d_hmac_routines() ->
    xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_hmac_init_raw_routine(),
            xa_air_rt_w1d_hmac_init_builtin(),
            xa_air_rt_w1d_hmac_mac_raw_routine(),
            xa_air_rt_w1d_hmac_mac_builtin()
        ]
    ).

