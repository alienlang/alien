% [Alien pure view (erlang) | 10 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_hmac_data/0, xa_air_rt_w1d_hmac_routines/0]).

%% Static error strings for invalid midstate/block arguments passed to HMAC-SHA256 and SHA-256 midstate builtins.
xa_air_rt_w1d_hmac_data() ->
    [
        [data, "rt_d_hmac_sha256_bad_st", "string", "bytes-hmac-sha256-mac: state must be 64 bytes\n"],
        [
            data,
            "rt_d_sha256_mid_bad_blk",
            "string",
            "bytes-sha256-midstate: input length must be a positive multiple of 64\n"
        ],
        [
            data,
            "rt_d_sha256_mid_bad_arg",
            "string",
            "bytes-sha256-from-midstate: invalid state, prefix, or output length\n"
        ],
        [
            data,
            "rt_d_sha256_slice_bad_arg",
            "string",
            "bytes-sha256-slice: invalid offset, length, or total size\n"
        ]
    ].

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
                            ['call-void', "rt_w1d_sha256_blocks_scalar", op, ['ptr->i64', scratch], 1],
                            ['call-void', "rt_w1d_sha256_blocks_scalar", ['ptr+', op, 32], ['+', ['ptr->i64', scratch], 64], 1]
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
                            ['call-void', "rt_sha256_blocks_shani", scratch, mp, nblks],
                            ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, mp, nblks]
                        ],
                        ['set!', pos, [shl, nblks, 6]]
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
                                ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['+', ['ptr->i64', scratch], 32], 2]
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
                                ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['+', ['ptr->i64', scratch], 32], 1]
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
                    ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['+', ['ptr->i64', scratch], 32], 1]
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

%% Compress `nblks` 64-byte blocks starting from SHA-256 IV into raw 32-byte midstate `out_obj + 16`.
% local
xa_air_rt_w1d_sha256_midstate_routines() ->
    [
        [
            routine,
            "rt_w1d_sha256_mid_bad_blk",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_fatal_str", [data, "rt_d_sha256_mid_bad_blk"]],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_sha256_midstate_raw",
            [[bp, i64], [nblks, i64], [out_obj, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [h0p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_h0"]]]],
                    [op, ptr, ['i64->ptr', ['+', out_obj, 16]]],
                    [shani, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]]
                ],
                [vstore, [vec, i8, 16], op, 0, [vload, [vec, i8, 16], h0p, 0]],
                [vstore, [vec, i8, 16], op, 16, [vload, [vec, i8, 16], h0p, 16]],
                [
                    'if',
                    ['!=', shani, 0],
                    ['call-void', "rt_sha256_blocks_shani", op, bp, nblks],
                    ['call-void', "rt_w1d_sha256_blocks_scalar", op, bp, nblks]
                ],
                [ret, ['i64->val', ['or', out_obj, 2]]]
            ]
        ],
        [
            routine,
            "rt_w1d_sha256_midstate_slow",
            [[blk, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    'call-void',
                    "rt_w1d_sb_charge",
                    [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', blk], 2]], 8], 6]
                ]
            ],
            [
                'let*',
                [
                    [out, val, [call, "rt_str_alloc", 32]],
                    [ob, i64, ['-', ['val->i64', blk], 2]],
                    [nblks, i64, [shr, [load, i64, ['i64->ptr', ob], 8], 6]],
                    [oo, i64, ['-', ['val->i64', out], 2]]
                ],
                [tailcall, "rt_w1d_sha256_midstate_raw", ['+', ob, 16], nblks, oo]
            ]
        ],
        [
            routine,
            "rt_b_bytes_sha256_midstate",
            [[blk, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wb, i64, ['val->i64', blk]]],
                ['if', ['!=', ['and', wb, 7], 2], [tailcall, "rt_w1d_err_not_str_val"]],
                [
                    'let*',
                    [[ob, i64, ['-', wb, 2]], [blen, i64, [load, i64, ['i64->ptr', ob], 8]]],
                    [
                        'if',
                        ['or', ['<=', blen, 0], ['!=', ['and', blen, 63], 0]],
                        [tailcall, "rt_w1d_sha256_mid_bad_blk"]
                    ],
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
                            [tailcall, "rt_w1d_sha256_midstate_slow", blk]
                        ],
                        ['hp-set', nxt],
                        [
                            'let',
                            [[op, ptr, ['i64->ptr', hp0]]],
                            [store, i64, op, 0, 14352],
                            [store, i64, op, 8, 32],
                            [store, i64, op, 48, 0],
                            [tailcall, "rt_w1d_sha256_midstate_raw", ['+', ob, 16], [shr, blen, 6], hp0]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Finalize SHA-256 from precomputed 32-byte midstate over `hdr || span[mp_i64..mp_i64+mlen)` with total byte length
%% `pfx + len(hdr) + mlen`, writing `out_len` (`1..32`) bytes into `out_obj + 16` and scrubbing stack scratch.
% local
xa_air_rt_w1d_sha256_from_mid_raw_routine() ->
    [
        [
            routine,
            "rt_w1d_sha256_from_mid_raw",
            [[st_p, i64], [hdr_obj, i64], [mp_i64, i64], [mlen, i64], [pfx, i64], [out_obj, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [scratch, ptr, [alloca, 160]],
                    [mblk, ptr, ['ptr+', scratch, 32]],
                    [sptr, ptr, ['i64->ptr', st_p]],
                    [hp, ptr, ['i64->ptr', ['+', hdr_obj, 16]]],
                    [hlen, i64, [load, i64, ['i64->ptr', hdr_obj], 8]],
                    [mp, ptr, ['i64->ptr', mp_i64]],
                    [olen, i64, [load, i64, ['i64->ptr', out_obj], 8]],
                    [tot_tail, i64, ['+', hlen, mlen]],
                    [tot_bits_be, i64, [bswap64, [shl, ['+', pfx, tot_tail], 3]]],
                    [shani, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_has_sha_ni"]], 0]],
                    [wipe_n, i64, 96]
                ],
                [store, i64, scratch, 0, [load, i64, sptr, 0]],
                [store, i64, scratch, 8, [load, i64, sptr, 8]],
                [store, i64, scratch, 16, [load, i64, sptr, 16]],
                [store, i64, scratch, 24, [load, i64, sptr, 24]],
                [
                    'if',
                    ['<', tot_tail, 56],
                    [
                        progn,
                        [store, i64, mblk, 0, 0],
                        [store, i64, mblk, 8, 0],
                        [store, i64, mblk, 16, 0],
                        [store, i64, mblk, 24, 0],
                        [store, i64, mblk, 32, 0],
                        [store, i64, mblk, 40, 0],
                        [store, i64, mblk, 48, 0],
                        [
                            'let',
                            [[i, i64, 0]],
                            [
                                while,
                                ['<=', ['+', i, 8], hlen],
                                [store, i64, mblk, i, [load, i64, hp, i]],
                                ['set!', i, ['+', i, 8]]
                            ],
                            [while, ['<', i, hlen], [store, i8, mblk, i, [load, i8, hp, i]], ['set!', i, ['+', i, 1]]]
                        ],
                        [
                            'let',
                            [[j, i64, 0], [dst, ptr, ['ptr+', mblk, hlen]]],
                            [
                                while,
                                ['<=', ['+', j, 8], mlen],
                                [store, i64, dst, j, [load, i64, mp, j]],
                                ['set!', j, ['+', j, 8]]
                            ],
                            [while, ['<', j, mlen], [store, i8, dst, j, [load, i8, mp, j]], ['set!', j, ['+', j, 1]]]
                        ],
                        [store, i8, mblk, tot_tail, [trunc, i8, 128]],
                        [store, i64, mblk, 56, tot_bits_be],
                        [
                            'if',
                            ['!=', shani, 0],
                            ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 32], 1],
                            ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['+', ['ptr->i64', scratch], 32], 1]
                        ]
                    ],
                    [
                        'let',
                        [[fill, i64, 0], [hpos, i64, 0], [mpos, i64, 0]],
                        ['set!', wipe_n, 160],
                        [
                            'if',
                            ['>=', hlen, 64],
                            [
                                'let',
                                [[nb, i64, [shr, hlen, 6]]],
                                [
                                    'if',
                                    ['!=', shani, 0],
                                    ['call-void', "rt_sha256_blocks_shani", scratch, ['+', hdr_obj, 16], nb],
                                    ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['+', hdr_obj, 16], nb]
                                ],
                                ['set!', hpos, [shl, nb, 6]]
                            ]
                        ],
                        [
                            'let',
                            [[hrem, i64, ['-', hlen, hpos]], [hsrc, ptr, ['ptr+', hp, hpos]], [hi, i64, 0]],
                            [while, ['<', hi, hrem], [store, i8, mblk, hi, [load, i8, hsrc, hi]], ['set!', hi, ['+', hi, 1]]],
                            ['set!', fill, hrem]
                        ],
                        [
                            'if',
                            ['>', fill, 0],
                            [
                                'let',
                                [[need, i64, ['-', 64, fill]]],
                                [
                                    'if',
                                    ['>=', mlen, need],
                                    [
                                        'let',
                                        [[k, i64, 0], [dst, ptr, ['ptr+', mblk, fill]]],
                                        [while, ['<', k, need], [store, i8, dst, k, [load, i8, mp, k]], ['set!', k, ['+', k, 1]]],
                                        [
                                            'if',
                                            ['!=', shani, 0],
                                            ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 32], 1],
                                            ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['+', ['ptr->i64', scratch], 32], 1]
                                        ],
                                        ['set!', fill, 0],
                                        ['set!', mpos, need]
                                    ],
                                    [
                                        'let',
                                        [[k, i64, 0], [dst, ptr, ['ptr+', mblk, fill]]],
                                        [while, ['<', k, mlen], [store, i8, dst, k, [load, i8, mp, k]], ['set!', k, ['+', k, 1]]],
                                        ['set!', fill, ['+', fill, mlen]],
                                        ['set!', mpos, mlen]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['>=', ['-', mlen, mpos], 64],
                            [
                                'let',
                                [[nb, i64, [shr, ['-', mlen, mpos], 6]]],
                                [
                                    'if',
                                    ['!=', shani, 0],
                                    ['call-void', "rt_sha256_blocks_shani", scratch, ['+', mp_i64, mpos], nb],
                                    ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['+', mp_i64, mpos], nb]
                                ],
                                ['set!', mpos, ['+', mpos, [shl, nb, 6]]]
                            ]
                        ],
                        [
                            'let',
                            [[mrem, i64, ['-', mlen, mpos]], [msrc, ptr, ['ptr+', mp, mpos]], [mi, i64, 0]],
                            [
                                while,
                                ['<', mi, mrem],
                                [store, i8, mblk, ['+', fill, mi], [load, i8, msrc, mi]],
                                ['set!', mi, ['+', mi, 1]]
                            ],
                            ['set!', fill, ['+', fill, mrem]]
                        ],
                        [store, i8, mblk, fill, [trunc, i8, 128]],
                        [
                            'let',
                            [[zi, i64, ['+', fill, 1]]],
                            [
                                'if',
                                ['>=', fill, 56],
                                [
                                    progn,
                                    [while, ['<', zi, 120], [store, i8, mblk, zi, [trunc, i8, 0]], ['set!', zi, ['+', zi, 1]]],
                                    [store, i64, mblk, 120, tot_bits_be],
                                    [
                                        'if',
                                        ['!=', shani, 0],
                                        ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 32], 2],
                                        ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['+', ['ptr->i64', scratch], 32], 2]
                                    ]
                                ],
                                [
                                    progn,
                                    [while, ['<', zi, 56], [store, i8, mblk, zi, [trunc, i8, 0]], ['set!', zi, ['+', zi, 1]]],
                                    [store, i64, mblk, 56, tot_bits_be],
                                    [
                                        'if',
                                        ['!=', shani, 0],
                                        ['call-void', "rt_sha256_blocks_shani", scratch, ['+', ['ptr->i64', scratch], 32], 1],
                                        ['call-void', "rt_w1d_sha256_blocks_scalar", scratch, ['+', ['ptr->i64', scratch], 32], 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[op, ptr, ['i64->ptr', ['+', out_obj, 16]]], [wi, i64, 0]],
                    [
                        while,
                        ['<=', ['+', wi, 4], olen],
                        [store, i32, op, wi, [bswap32, [load, i32, scratch, wi]]],
                        ['set!', wi, ['+', wi, 4]]
                    ],
                    [
                        'if',
                        ['<', wi, olen],
                        [
                            progn,
                            [store, i32, mblk, 0, [bswap32, [load, i32, scratch, wi]]],
                            [
                                'let',
                                [[bi, i64, 0], ['rem', i64, ['-', olen, wi]]],
                                [
                                    while,
                                    ['<', bi, 'rem'],
                                    [store, i8, op, ['+', wi, bi], [load, i8, mblk, bi]],
                                    ['set!', bi, ['+', bi, 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[base, i64, ['ptr->i64', scratch]], [zi, i64, 0]],
                    [
                        while,
                        ['<', zi, wipe_n],
                        ['store-rel', i64, ['i64->ptr', ['+', base, zi]], 0, 0],
                        ['set!', zi, ['+', zi, 8]]
                    ]
                ],
                [fence],
                [ret, ['i64->val', ['or', out_obj, 2]]]
            ]
        ]
    ].

%% Frameless tailcall entrypoint `bytes-sha256-from-midstate(st32, hdr, msg, prefix_bytes, out_len)` plus slow/error helpers.
% local
xa_air_rt_w1d_sha256_from_mid_builtin() ->
    [
        [
            routine,
            "rt_w1d_sha256_mid_bad_arg",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_fatal_str", [data, "rt_d_sha256_mid_bad_arg"]],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_sha256_from_mid_slow",
            [[st32, val], [hdr, val], [msg, val], [pfx_v, val], [olen_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[pfx, i64, [sar, ['val->i64', pfx_v], 3]], [olen, i64, [sar, ['val->i64', olen_v], 3]]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        'let',
                        [
                            [hl, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', hdr], 2]], 8]],
                            [ml, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', msg], 2]], 8]]
                        ],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', ['+', hl, ml], 8], 6]]]
                    ]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", olen]],
                        [os, i64, ['-', ['val->i64', st32], 2]],
                        [oh, i64, ['-', ['val->i64', hdr], 2]],
                        [om, i64, ['-', ['val->i64', msg], 2]],
                        [ml, i64, [load, i64, ['i64->ptr', om], 8]],
                        [oo, i64, ['-', ['val->i64', out], 2]]
                    ],
                    [tailcall, "rt_w1d_sha256_from_mid_raw", ['+', os, 16], oh, ['+', om, 16], ml, pfx, oo]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_sha256_from_midstate",
            [[st32, val], [hdr, val], [msg, val], [pfx_v, val], [olen_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [
                    [ws, i64, ['val->i64', st32]],
                    [wh, i64, ['val->i64', hdr]],
                    [wm, i64, ['val->i64', msg]],
                    [wp, i64, ['val->i64', pfx_v]],
                    [wo, i64, ['val->i64', olen_v]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', ws, 7], 2], ['!=', ['and', wh, 7], 2], ['!=', ['and', wm, 7], 2]],
                    [tailcall, "rt_w1d_err_not_str_val"]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wp, 7], 0], ['!=', ['and', wo, 7], 0]],
                    [tailcall, "rt_w1d_err_not_num_val"]
                ],
                [
                    'let*',
                    [
                        [os0, i64, ['-', ws, 2]],
                        [oh0, i64, ['-', wh, 2]],
                        [om0, i64, ['-', wm, 2]],
                        [pfx, i64, [sar, wp, 3]],
                        [olen, i64, [sar, wo, 3]],
                        [hlen, i64, [load, i64, ['i64->ptr', oh0], 8]],
                        [mlen, i64, [load, i64, ['i64->ptr', om0], 8]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['!=', [load, i64, ['i64->ptr', os0], 8], 32],
                            ['<', pfx, 0],
                            ['!=', ['and', pfx, 63], 0],
                            ['>', pfx, 72057594037927936],
                            ['<', olen, 1],
                            ['>', olen, 32],
                            ['>', ['+', hlen, mlen], 536870912]
                        ],
                        [tailcall, "rt_w1d_sha256_mid_bad_arg"]
                    ],
                    [
                        'let*',
                        [
                            [totb, i64, ['and', ['+', olen, 24], -8]],
                            [hp0, i64, ['hp-get']],
                            [lim, i64, ['hl-get']],
                            [nxt, i64, ['+', hp0, totb]]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['==', ['tc-load', sandbox], 2],
                                ['!=', ['tc-load', 'arena-depth'], 0],
                                ['u<', nxt, hp0],
                                ['u>', nxt, lim]
                            ],
                            [tailcall, "rt_w1d_sha256_from_mid_slow", st32, hdr, msg, pfx_v, olen_v]
                        ],
                        ['hp-set', nxt],
                        [
                            'let',
                            [[op, ptr, ['i64->ptr', hp0]]],
                            [store, i64, op, 0, ['or', [shl, totb, 8], 16]],
                            [store, i64, op, 8, olen],
                            [store, i64, ['i64->ptr', nxt], -8, 0],
                            [tailcall, "rt_w1d_sha256_from_mid_raw", ['+', os0, 16], oh0, ['+', om0, 16], mlen, pfx, hp0]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Frameless tailcall entrypoint `bytes-sha256-slice(hdr, data, off, slen) -> str(32)` computing zero-copy
%% SHA-256(hdr || data[off..off+slen)) via the shared SHA-NI / scalar streaming core.
% local
xa_air_rt_w1d_sha256_slice_builtin() ->
    [
        [
            routine,
            "rt_w1d_sha256_slice_bad_arg",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_fatal_str", [data, "rt_d_sha256_slice_bad_arg"]],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_w1d_sha256_slice_slow",
            [[hdr, val], [data, val], [off_v, val], [slen_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[off, i64, [sar, ['val->i64', off_v], 3]], [slen, i64, [sar, ['val->i64', slen_v], 3]]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        'let',
                        [[hl, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', hdr], 2]], 8]]],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', ['+', hl, slen], 8], 6]]]
                    ]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", 32]],
                        [oh, i64, ['-', ['val->i64', hdr], 2]],
                        [od, i64, ['-', ['val->i64', data], 2]],
                        [oo, i64, ['-', ['val->i64', out], 2]]
                    ],
                    [
                        tailcall,
                        "rt_w1d_sha256_from_mid_raw",
                        ['val->i64', [data, "rt_d_sha_h0"]],
                        oh,
                        ['+', ['+', od, 16], off],
                        slen,
                        0,
                        oo
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_sha256_slice",
            [[hdr, val], [data, val], [off_v, val], [slen_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [
                    [wh, i64, ['val->i64', hdr]],
                    [wd, i64, ['val->i64', data]],
                    [wo, i64, ['val->i64', off_v]],
                    [wl, i64, ['val->i64', slen_v]]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wh, 7], 2], ['!=', ['and', wd, 7], 2]],
                    [tailcall, "rt_w1d_err_not_str_val"]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wo, 7], 0], ['!=', ['and', wl, 7], 0]],
                    [tailcall, "rt_w1d_err_not_num_val"]
                ],
                [
                    'let*',
                    [
                        [oh0, i64, ['-', wh, 2]],
                        [od0, i64, ['-', wd, 2]],
                        [off, i64, [sar, wo, 3]],
                        [slen, i64, [sar, wl, 3]],
                        [hlen, i64, [load, i64, ['i64->ptr', oh0], 8]],
                        [dlen, i64, [load, i64, ['i64->ptr', od0], 8]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['<', off, 0],
                            ['<', slen, 0],
                            ['>', off, dlen],
                            ['>', slen, ['-', dlen, off]],
                            ['>', ['+', hlen, slen], 536870912]
                        ],
                        [tailcall, "rt_w1d_sha256_slice_bad_arg"]
                    ],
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
                            [tailcall, "rt_w1d_sha256_slice_slow", hdr, data, off_v, slen_v]
                        ],
                        ['hp-set', nxt],
                        [
                            'let',
                            [[op, ptr, ['i64->ptr', hp0]]],
                            [store, i64, op, 0, 14352],
                            [store, i64, op, 8, 32],
                            [store, i64, op, 48, 0],
                            [
                                tailcall,
                                "rt_w1d_sha256_from_mid_raw",
                                ['val->i64', [data, "rt_d_sha_h0"]],
                                oh0,
                                ['+', ['+', od0, 16], off],
                                slen,
                                0,
                                hp0
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Complete keyed HMAC-SHA256 & SHA-256 midstate routine list merged into `xa-air-rt-w1d-routines`.
xa_air_rt_w1d_hmac_routines() ->
    xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_hmac_init_raw_routine(),
            xa_air_rt_w1d_hmac_init_builtin(),
            xa_air_rt_w1d_hmac_mac_raw_routine(),
            xa_air_rt_w1d_hmac_mac_builtin(),
            xa_air_rt_w1d_sha256_midstate_routines(),
            xa_air_rt_w1d_sha256_from_mid_raw_routine(),
            xa_air_rt_w1d_sha256_from_mid_builtin(),
            xa_air_rt_w1d_sha256_slice_builtin()
        ]
    ).

