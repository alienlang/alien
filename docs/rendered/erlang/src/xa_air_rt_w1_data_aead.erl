% [Alien pure view (erlang) | 91 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1d_aead_base_data/0, xa_air_rt_w1d_aead_data/0, xa_air_rt_w1d_keccak_data/0, xa_air_rt_w1d_aes_bp_sbox/4, xa_air_rt_w1d_aes_sr/1, xa_air_rt_w1d_aes_isr/1, xa_air_rt_w1d_aes_rr1/1, xa_air_rt_w1d_aes_rr2/1, xa_air_rt_w1d_kk_rc_halves/0, xa_air_rt_w1d_kk_rc_bytes/2, xa_air_rt_w1d_kk_rho/0, xa_air_rt_w1d_kk_v/2, xa_air_rt_w1d_kk_rotl/2, xa_air_rt_w1d_kk_loads/2, xa_air_rt_w1d_kk_stores/2, xa_air_rt_w1d_kk_theta/3, xa_air_rt_w1d_kk_rhopi/3, xa_air_rt_w1d_kk_chi/2, xa_air_rt_w1d_keccak_f1600_routine/0, xa_air_rt_w1d_keccak_routines/0, xa_air_rt_w1d_pq_mldsa_zetas/0, xa_air_rt_w1d_pq_mlkem_zetas/0, xa_air_rt_w1d_pq_i32_bytes/2, xa_air_rt_w1d_pq_aux4/5, xa_air_rt_w1d_pq_zs/3, xa_air_rt_w1d_pq_aux_tbl/5, xa_air_rt_w1d_pq_aux_vals/0, xa_air_rt_w1d_pq_mul_zetas/3, xa_air_rt_w1d_pq_data/0, xa_air_rt_w1d_pq_ntt_routines/0, xa_air_rt_w1d_sha512_k_halves/0, xa_air_rt_w1d_sha512_iv_halves/0, xa_air_rt_w1d_sha384_iv_halves/0, xa_air_rt_w1d_sha512_data/0, xa_air_rt_w1d_rotr64/2, xa_air_rt_w1d_sha512_block_routine/0, xa_air_rt_w1d_sha512_routines/0, xa_air_rt_w1d_ecc_data/0, xa_air_rt_w1d_ecc_routines/0, xa_air_rt_w1d_aead_stubs_for/1, xa_air_rt_w1d_aead_nonx64_stubs/0, xa_air_rt_w1d_aead_a64_stubs/0, xa_air_rt_w1d_aead_routines/0, xa_air_rt_w1d_aead_routines_lazy/0]).

%% Data definitions for AEAD, Keccak and SHA-512: lazy CPUID flag words, public AES Rcon, Keccak iota constants,
%% SHA-512 round constants and initial values, and error strings.
%% Core AEAD/AES-ECB/CBC/CTR static data shared by `xa-air-rt-w1d-aead-data` and lazy MIR data selection.
xa_air_rt_w1d_aead_base_data() ->
    Da0 = [[data, "rt_d_aead_hw_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]]],
    Ds1 = "rt_d_aead_no_hw\tALIEN_NO_HW_AEAD|rt_d_a64_sha2\tALIEN_A64_SHA2|",
    Da1 = xa_air_rt_parse_str_data_rev(Ds1, 0, al_len(Ds1), Da0),
    Da2 = al_cons([data, "rt_d_sha_hw_probed", "raw", [0, 0, 0, 0, 0, 0, 0, 0]], Da1),
    Ds3 = "rt_d_aead_bad_key\tAEAD: invalid key length\n|rt_d_aead_bad_nonce\tAEAD: invalid nonce length\n|rt_d_aead_bad_blk\tAES-128-ECB: block must be 16 bytes\n|rt_d_aes256_ecb_bad_key\tAES-256-ECB: key must be 32 bytes\n|rt_d_aes256_ecb_bad_blk\tAES-256-ECB: block must be 16 bytes\n|rt_d_aes128_dec_bad_key\tAES-128-ECB-decrypt: key must be 16 bytes\n|rt_d_aes128_dec_bad_blk\tAES-128-ECB-decrypt: block must be 16 bytes\n|rt_d_aes256_dec_bad_key\tAES-256-ECB-decrypt: key must be 32 bytes\n|rt_d_aes256_dec_bad_blk\tAES-256-ECB-decrypt: block must be 16 bytes\n|rt_d_aes128_cbc_bad_key\tAES-128-CBC-MAC: key must be 16 bytes\n|rt_d_aes128_cbc_bad_iv\tAES-128-CBC-MAC: iv must be 16 bytes\n|rt_d_aes128_cbc_bad_blks\tAES-128-CBC-MAC: blocks length must be a multiple of 16 bytes\n|rt_d_aes128_ctr_bad_key\tAES-128-CTR32BE: key must be 16 bytes\n|rt_d_aes128_ctr_bad_iv\tAES-128-CTR32BE: iv must be 16 bytes\n|rt_d_aead_too_long\tAEAD: plaintext exceeds the per-nonce length limit\n|",
    _Th1 = Da2,
    _Th2 = xa_air_rt_parse_str_data_rev(Ds3, 0, al_len(Ds3), _Th1),
    _Th3 = al_cons([data, "rt_d_aes_rcon", "raw", [1, 2, 4, 8, 16, 32, 64, 128, 27, 54, 0, 0, 0, 0, 0, 0]], _Th2),
    lists:reverse(_Th3).

xa_air_rt_w1d_aead_data() ->
    xa_append_fast(
        xa_air_rt_w1d_aead_base_data(),
        xa_append_fast(
            xa_air_rt_w1d_keccak_data(),
            xa_append_fast(
                xa_air_rt_w1d_pq_data(),
                xa_append_fast(xa_air_rt_w1d_sha512_data(), xa_air_rt_w1d_ecc_data())
            )
        )
    ).

%% Keccak data: the 24 FIPS 202 iota round constants as little-endian 64-bit slots and the parameter error string.
xa_air_rt_w1d_keccak_data() ->
    [
        [data, "rt_d_keccak_rc", "raw", xa_air_rt_w1d_kk_rc_bytes(xa_air_rt_w1d_kk_rc_halves(), nil)],
        [
            data,
            "rt_d_keccak_bad",
            "string",
            "Keccak: invalid sponge rate, domain byte, output length or state\n"
        ],
        [data, "rt_d_pqc_hw_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]]
    ].

%% Boyar-Peralta 2011 115-gate AES S-box Boolean circuit rows `(dst op a b)` (x = XOR, a = AND, n = XNOR).
% local
xa_air_rt_w1d_aes_bp_gates() ->
    [
        [y14, x, x3, x5],
        [y13, x, x0, x6],
        [y9, x, x0, x3],
        [y8, x, x0, x5],
        [t0, x, x1, x2],
        [y1, x, t0, x7],
        [y4, x, y1, x3],
        [y12, x, y13, y14],
        [y2, x, y1, x0],
        [y5, x, y1, x6],
        [y3, x, y5, y8],
        [t1, x, x4, y12],
        [y15, x, t1, x5],
        [y20, x, t1, x1],
        [y6, x, y15, x7],
        [y10, x, y15, t0],
        [y11, x, y20, y9],
        [y7, x, x7, y11],
        [y17, x, y10, y11],
        [y19, x, y10, y8],
        [y16, x, t0, y11],
        [y21, x, y13, y16],
        [y18, x, x0, y16],
        [t2, a, y12, y15],
        [t3, a, y3, y6],
        [t4, x, t3, t2],
        [t5, a, y4, x7],
        [t6, x, t5, t2],
        [t7, a, y13, y16],
        [t8, a, y5, y1],
        [t9, x, t8, t7],
        [t10, a, y2, y7],
        [t11, x, t10, t7],
        [t12, a, y9, y11],
        [t13, a, y14, y17],
        [t14, x, t13, t12],
        [t15, a, y8, y10],
        [t16, x, t15, t12],
        [t17, x, t4, t14],
        [t18, x, t6, t16],
        [t19, x, t9, t14],
        [t20, x, t11, t16],
        [t21, x, t17, y20],
        [t22, x, t18, y19],
        [t23, x, t19, y21],
        [t24, x, t20, y18],
        [t25, x, t21, t22],
        [t26, a, t21, t23],
        [t27, x, t24, t26],
        [t28, a, t25, t27],
        [t29, x, t28, t22],
        [t30, x, t23, t24],
        [t31, x, t22, t26],
        [t32, a, t31, t30],
        [t33, x, t32, t24],
        [t34, x, t23, t33],
        [t35, x, t27, t33],
        [t36, a, t24, t35],
        [t37, x, t36, t34],
        [t38, x, t27, t36],
        [t39, a, t29, t38],
        [t40, x, t25, t39],
        [t41, x, t40, t37],
        [t42, x, t29, t33],
        [t43, x, t29, t40],
        [t44, x, t33, t37],
        [t45, x, t42, t41],
        [z0, a, t44, y15],
        [z1, a, t37, y6],
        [z2, a, t33, x7],
        [z3, a, t43, y16],
        [z4, a, t40, y1],
        [z5, a, t29, y7],
        [z6, a, t42, y11],
        [z7, a, t45, y17],
        [z8, a, t41, y10],
        [z9, a, t44, y12],
        [z10, a, t37, y3],
        [z11, a, t33, y4],
        [z12, a, t43, y13],
        [z13, a, t40, y5],
        [z14, a, t29, y2],
        [z15, a, t42, y9],
        [z16, a, t45, y14],
        [z17, a, t41, y8],
        [t46, x, z15, z16],
        [t47, x, z10, z11],
        [t48, x, z5, z13],
        [t49, x, z9, z10],
        [t50, x, z2, z12],
        [t51, x, z2, z5],
        [t52, x, z7, z8],
        [t53, x, z0, z3],
        [t54, x, z6, z7],
        [t55, x, z16, z17],
        [t56, x, z12, t48],
        [t57, x, t50, t53],
        [t58, x, z4, t46],
        [t59, x, z3, t54],
        [t60, x, t46, t57],
        [t61, x, z14, t57],
        [t62, x, t52, t58],
        [t63, x, t49, t58],
        [t64, x, z4, t59],
        [t65, x, t61, t62],
        [t66, x, z1, t63],
        [s0, x, t59, t63],
        [s6, n, t56, t62],
        [s7, n, t48, t60],
        [t67, x, t64, t65],
        [s3, x, t53, t66],
        [s4, x, t51, t66],
        [s5, x, t47, t65],
        [s1, n, t64, s3],
        [s2, n, t55, t67]
    ].

%% Prefix Boyar-Peralta gate variable symbol `s` with `sbx_` to keep Alien-S locals distinct.
% local
xa_air_rt_w1d_aes_bp_sym(S) ->
    al_sym(("sbx_" ++ al_str(S))).

%% Emit input plane bindings `sbx_x{7-i}` from `ins` (LSB-first `p0..p7`).
% local
xa_air_rt_w1d_aes_bp_in(I, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            xa_air_rt_w1d_aes_bp_in(
                (I + 1),
                al_cdr(Xs),
                al_cons([xa_air_rt_w1d_aes_bp_sym(al_sym(("x" ++ al_str((7 - I))))), i64, al_car(Xs)], Acc)
            )
    end.

%% Emit 115 Boyar-Peralta gate bindings using `ones` as the active-lane XNOR mask.
% local
xa_air_rt_w1d_aes_bp_emit(Ones, Gs, Acc) ->
    case (Gs =:= nil orelse Gs =:= []) of
        true -> Acc;
        false ->
            G = al_car(Gs),
            Op = al_car(al_cdr(G)),
            Ga = xa_air_rt_w1d_aes_bp_sym(al_car(al_cdr(al_cdr(G)))),
            Gb = xa_air_rt_w1d_aes_bp_sym(al_car(al_cdr(al_cdr(al_cdr(G))))),
            Rhs = case (Op =:= a) of
                true -> ['and', Ga, Gb];
                false -> case (Op =:= n) of
                    true -> ['xor', ['xor', Ga, Gb], Ones];
                    false -> ['xor', Ga, Gb]
                end
            end,
            xa_air_rt_w1d_aes_bp_emit(
                Ones,
                al_cdr(Gs),
                al_cons([xa_air_rt_w1d_aes_bp_sym(al_car(G)), i64, Rhs], Acc)
            )
    end.

%% Emit output plane bindings `outs` (LSB-first `s0..s7`) from `sbx_s{7-i}`.
% local
xa_air_rt_w1d_aes_bp_out(I, Os, Acc) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> Acc;
        false ->
            xa_air_rt_w1d_aes_bp_out(
                (I + 1),
                al_cdr(Os),
                al_cons([al_car(Os), i64, xa_air_rt_w1d_aes_bp_sym(al_sym(("s" ++ al_str((7 - I)))))], Acc)
            )
    end.

%% Build an Alien-S `(let* ...)` evaluating the Boyar-Peralta AES S-box over 8 bit-planes `ins` -> `outs`.
xa_air_rt_w1d_aes_bp_sbox(Ones, Ins, Outs, Body) ->
    B1 = xa_air_rt_w1d_aes_bp_in(0, Ins, nil),
    B2 = xa_air_rt_w1d_aes_bp_emit(Ones, xa_air_rt_w1d_aes_bp_gates(), B1),
    B3 = xa_air_rt_w1d_aes_bp_out(0, Outs, B2),
    ['let*', lists:reverse(B3), Body].

%% 4-lane 64-bit ShiftRows AST on one bit-plane `p` (each 16-bit lane stores byte (r,c) at bit 4r+c).
xa_air_rt_w1d_aes_sr(P) ->
    [
        'or',
        [
            'or',
            ['or', ['and', P, 4222189076152335], ['and', [shr, P, 1], 31525678435270768]],
            ['or', ['and', [shl, P, 3], 36029346783166592], ['and', [shr, P, 2], 216176080698999552]]
        ],
        [
            'or',
            ['or', ['and', [shl, P, 2], 864704322795998208], ['and', [shr, P, 3], 1152939097061330944]],
            ['and', [shl, P, 1], -2305596714850918400]
        ]
    ].

%% 4-lane 64-bit InvShiftRows AST on one bit-plane `p`.
xa_air_rt_w1d_aes_isr(P) ->
    [
        'or',
        [
            'or',
            ['or', ['and', P, 4222189076152335], ['and', [shl, P, 1], 63051356870541536]],
            ['or', ['and', [shr, P, 3], 4503668347895824], ['and', [shr, P, 2], 216176080698999552]]
        ],
        [
            'or',
            ['or', ['and', [shl, P, 2], 864704322795998208], ['and', [shr, P, 1], 8070573679429316608]],
            ['and', [shl, P, 3], -9223231297218904064]
        ]
    ].

%% 4-lane 64-bit column row-rotation by 1 AST on one bit-plane `p`.
xa_air_rt_w1d_aes_rr1(P) ->
    ['or', ['and', [shr, P, 4], 1152657617789587455], ['and', [shl, P, 12], -1152657617789587456]].

%% 4-lane 64-bit column row-rotation by 2 AST on one bit-plane `p`.
xa_air_rt_w1d_aes_rr2(P) ->
    ['or', ['and', [shr, P, 8], 71777214294589695], ['and', [shl, P, 8], -71777214294589696]].

%% Shared constant-time bitsliced Boyar-Peralta AES S-box over 8 bit-planes in `pl[0..56]` with XNOR mask `m`.
% local
xa_air_rt_w1d_aes_bp_sbox_routine() ->
    [
        routine,
        "rt_w1d_aes_bp_sbox_planes",
        [[pl, ptr], [m, i64]],
        '->',
        nil,
        [attrs, noguard, 'no-tc', noinline],
        [
            'let',
            [
                [p0, i64, [load, i64, pl, 0]],
                [p1, i64, [load, i64, pl, 8]],
                [p2, i64, [load, i64, pl, 16]],
                [p3, i64, [load, i64, pl, 24]],
                [p4, i64, [load, i64, pl, 32]],
                [p5, i64, [load, i64, pl, 40]],
                [p6, i64, [load, i64, pl, 48]],
                [p7, i64, [load, i64, pl, 56]]
            ],
            xa_air_rt_w1d_aes_bp_sbox(
                m,
                [p0, p1, p2, p3, p4, p5, p6, p7],
                [s0, s1, s2, s3, s4, s5, s6, s7],
                [
                    progn,
                    [store, i64, pl, 0, s0],
                    [store, i64, pl, 8, s1],
                    [store, i64, pl, 16, s2],
                    [store, i64, pl, 24, s3],
                    [store, i64, pl, 32, s4],
                    [store, i64, pl, 40, s5],
                    [store, i64, pl, 48, s6],
                    [store, i64, pl, 56, s7]
                ]
            )
        ]
    ].

%% Generated routine `rt_w1d_aes_sub_bytes(x)`: constant-time bitsliced Boyar-Peralta S-box over 8 byte lanes.
% local
xa_air_rt_w1d_aes_sub_bytes_routine() ->
    [
        routine,
        "rt_w1d_aes_sub_bytes",
        [[x, i64]],
        '->',
        [i64],
        [attrs, noguard, 'no-tc'],
        [
            'let',
            [[pl, ptr, [alloca, 64]], [m, i64, 72340172838076673]],
            [
                '$x3',
                pl,
                0,
                ['and', x, m],
                8,
                ['and', [shr, x, 1], m],
                16,
                ['and', [shr, x, 2], m],
                24,
                ['and', [shr, x, 3], m],
                32,
                ['and', [shr, x, 4], m],
                40,
                ['and', [shr, x, 5], m],
                48,
                ['and', [shr, x, 6], m],
                56,
                ['and', [shr, x, 7], m]
            ],
            ['call-void', "rt_w1d_aes_bp_sbox_planes", pl, m],
            [
                '$x9',
                [
                    res,
                    [
                        'or',
                        [
                            'or',
                            ['or', [load, i64, pl, 0], [shl, [load, i64, pl, 8], 1]],
                            ['or', [shl, [load, i64, pl, 16], 2], [shl, [load, i64, pl, 24], 3]]
                        ],
                        [
                            'or',
                            ['or', [shl, [load, i64, pl, 32], 4], [shl, [load, i64, pl, 40], 5]],
                            ['or', [shl, [load, i64, pl, 48], 6], [shl, [load, i64, pl, 56], 7]]
                        ]
                    ]
                ],
                ['call-void', "rt_w1d_aead_zero_buf", pl, 64],
                [ret, res]
            ]
        ]
    ].

%% Generated routine `rt_w1d_aes_enc_planes(rkp, nr, pl)`: constant-time 4-block bitsliced AES encryption in place.
% local
xa_air_rt_w1d_aes_enc_planes_routine() ->
    [
        routine,
        "rt_w1d_aes_enc_planes",
        [[rkp, ptr], [nr, i64], [pl, ptr]],
        '->',
        nil,
        [attrs, noguard, 'no-tc'],
        [
            'let',
            [[r, i64, 1]],
            [store, i64, pl, 0, ['xor', [load, i64, pl, 0], [load, i64, rkp, 0]]],
            [store, i64, pl, 8, ['xor', [load, i64, pl, 8], [load, i64, rkp, 8]]],
            [store, i64, pl, 16, ['xor', [load, i64, pl, 16], [load, i64, rkp, 16]]],
            [store, i64, pl, 24, ['xor', [load, i64, pl, 24], [load, i64, rkp, 24]]],
            [store, i64, pl, 32, ['xor', [load, i64, pl, 32], [load, i64, rkp, 32]]],
            [store, i64, pl, 40, ['xor', [load, i64, pl, 40], [load, i64, rkp, 40]]],
            [store, i64, pl, 48, ['xor', [load, i64, pl, 48], [load, i64, rkp, 48]]],
            [store, i64, pl, 56, ['xor', [load, i64, pl, 56], [load, i64, rkp, 56]]],
            [
                while,
                ['<=', r, nr],
                ['call-void', "rt_w1d_aes_bp_sbox_planes", pl, -1],
                [
                    'let*',
                    [
                        [ro, i64, [shl, r, 6]],
                        [u0, i64, xa_air_rt_w1d_aes_sr([load, i64, pl, 0])],
                        [u1, i64, xa_air_rt_w1d_aes_sr([load, i64, pl, 8])],
                        [u2, i64, xa_air_rt_w1d_aes_sr([load, i64, pl, 16])],
                        [u3, i64, xa_air_rt_w1d_aes_sr([load, i64, pl, 24])],
                        [u4, i64, xa_air_rt_w1d_aes_sr([load, i64, pl, 32])],
                        [u5, i64, xa_air_rt_w1d_aes_sr([load, i64, pl, 40])],
                        [u6, i64, xa_air_rt_w1d_aes_sr([load, i64, pl, 48])],
                        [u7, i64, xa_air_rt_w1d_aes_sr([load, i64, pl, 56])]
                    ],
                    [
                        'if',
                        ['<', r, nr],
                        [
                            'let*',
                            [
                                [v0, i64, xa_air_rt_w1d_aes_rr1(u0)],
                                [v1, i64, xa_air_rt_w1d_aes_rr1(u1)],
                                [v2, i64, xa_air_rt_w1d_aes_rr1(u2)],
                                [v3, i64, xa_air_rt_w1d_aes_rr1(u3)],
                                [v4, i64, xa_air_rt_w1d_aes_rr1(u4)],
                                [v5, i64, xa_air_rt_w1d_aes_rr1(u5)],
                                [v6, i64, xa_air_rt_w1d_aes_rr1(u6)],
                                [v7, i64, xa_air_rt_w1d_aes_rr1(u7)],
                                [t0, i64, ['xor', u0, v0]],
                                [t1, i64, ['xor', u1, v1]],
                                [t2, i64, ['xor', u2, v2]],
                                [t3, i64, ['xor', u3, v3]],
                                [t4, i64, ['xor', u4, v4]],
                                [t5, i64, ['xor', u5, v5]],
                                [t6, i64, ['xor', u6, v6]],
                                [t7, i64, ['xor', u7, v7]]
                            ],
                            [
                                store,
                                i64,
                                pl,
                                0,
                                ['xor', ['xor', t7, v0], ['xor', xa_air_rt_w1d_aes_rr2(t0), [load, i64, rkp, ro]]]
                            ],
                            [
                                store,
                                i64,
                                pl,
                                8,
                                [
                                    'xor',
                                    ['xor', ['xor', t0, t7], v1],
                                    ['xor', xa_air_rt_w1d_aes_rr2(t1), [load, i64, rkp, ['+', ro, 8]]]
                                ]
                            ],
                            [
                                store,
                                i64,
                                pl,
                                16,
                                ['xor', ['xor', t1, v2], ['xor', xa_air_rt_w1d_aes_rr2(t2), [load, i64, rkp, ['+', ro, 16]]]]
                            ],
                            [
                                store,
                                i64,
                                pl,
                                24,
                                [
                                    'xor',
                                    ['xor', ['xor', t2, t7], v3],
                                    ['xor', xa_air_rt_w1d_aes_rr2(t3), [load, i64, rkp, ['+', ro, 24]]]
                                ]
                            ],
                            [
                                store,
                                i64,
                                pl,
                                32,
                                [
                                    'xor',
                                    ['xor', ['xor', t3, t7], v4],
                                    ['xor', xa_air_rt_w1d_aes_rr2(t4), [load, i64, rkp, ['+', ro, 32]]]
                                ]
                            ],
                            [
                                store,
                                i64,
                                pl,
                                40,
                                ['xor', ['xor', t4, v5], ['xor', xa_air_rt_w1d_aes_rr2(t5), [load, i64, rkp, ['+', ro, 40]]]]
                            ],
                            [
                                store,
                                i64,
                                pl,
                                48,
                                ['xor', ['xor', t5, v6], ['xor', xa_air_rt_w1d_aes_rr2(t6), [load, i64, rkp, ['+', ro, 48]]]]
                            ],
                            [
                                store,
                                i64,
                                pl,
                                56,
                                ['xor', ['xor', t6, v7], ['xor', xa_air_rt_w1d_aes_rr2(t7), [load, i64, rkp, ['+', ro, 56]]]]
                            ]
                        ],
                        [
                            progn,
                            [store, i64, pl, 0, ['xor', u0, [load, i64, rkp, ro]]],
                            [store, i64, pl, 8, ['xor', u1, [load, i64, rkp, ['+', ro, 8]]]],
                            [store, i64, pl, 16, ['xor', u2, [load, i64, rkp, ['+', ro, 16]]]],
                            [store, i64, pl, 24, ['xor', u3, [load, i64, rkp, ['+', ro, 24]]]],
                            [store, i64, pl, 32, ['xor', u4, [load, i64, rkp, ['+', ro, 32]]]],
                            [store, i64, pl, 40, ['xor', u5, [load, i64, rkp, ['+', ro, 40]]]],
                            [store, i64, pl, 48, ['xor', u6, [load, i64, rkp, ['+', ro, 48]]]],
                            [store, i64, pl, 56, ['xor', u7, [load, i64, rkp, ['+', ro, 56]]]]
                        ]
                    ]
                ],
                ['set!', r, ['+', r, 1]]
            ]
        ]
    ].

%% Portable constant-time bitsliced AES-128/256 key expansion, plane pack/unpack, and single-block encryption.
% local
xa_air_rt_w1d_aead_aes_sw() ->
    [xa_air_rt_w1d_aes_bp_sbox_routine() | [xa_air_rt_w1d_aes_sub_bytes_routine() | al_cons(xa_air_rt_w1d_aes_enc_planes_routine(), [
    [
        routine,
        "rt_w1d_aes_zero_regs",
        [[z, ptr]],
        '->',
        [i64],
        [attrs, noguard, 'no-tc', noinline],
        [
            '$x8',
            [
                v0,
                ['load-acq', i64, z, 0],
                v1,
                ['load-acq', i64, z, 8],
                v2,
                ['load-acq', i64, z, 16],
                v3,
                ['load-acq', i64, z, 24],
                v4,
                ['load-acq', i64, z, 32],
                v5,
                ['load-acq', i64, z, 40],
                v6,
                ['load-acq', i64, z, 48],
                v7,
                ['load-acq', i64, z, 56],
                v8,
                ['load-acq', i64, z, 64],
                v9,
                ['load-acq', i64, z, 72],
                v10,
                ['load-acq', i64, z, 80],
                v11,
                ['load-acq', i64, z, 88],
                v12,
                ['load-acq', i64, z, 96],
                v13,
                ['load-acq', i64, z, 104]
            ],
            [
                ret,
                [
                    'xor',
                    ['xor', ['xor', ['xor', v0, v1], ['xor', v2, v3]], ['xor', ['xor', v4, v5], ['xor', v6, v7]]],
                    ['xor', ['xor', ['xor', v8, v9], ['xor', v10, v11]], ['xor', v12, v13]]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_aes_scrub_stack",
        nil,
        '->',
        nil,
        [attrs, noguard, 'no-tc', noinline],
        [
            'let',
            [[buf, ptr, [alloca, 3072]]],
            ['call-void', "rt_w1d_aead_zero_buf", buf, 3072],
            ['$x9', [z, [call, "rt_w1d_aes_zero_regs", buf]], ['set!', z, z]]
        ]
    ],
    [
        routine,
        "rt_w1d_aes128_expand_sw",
        [[kp, i64], [rk, ptr]],
        '->',
        nil,
        [attrs, noguard, 'no-tc'],
        [
            'let',
            [[rc, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_aes_rcon"]]]]],
            [memcpy, rk, ['i64->ptr', kp], 16],
            [
                '$x9',
                [r, 0],
                [
                    while,
                    ['<', r, 10],
                    [
                        'let*',
                        [
                            [
                                '$x2',
                                po,
                                ['*', r, 16],
                                no,
                                ['+', po, 16],
                                word,
                                [zext, i64, [load, i32, rk, ['+', po, 12]]],
                                rot,
                                ['or', [shr, word, 8], [shl, word, 24]],
                                sb,
                                [call, "rt_w1d_aes_sub_bytes", rot]
                            ],
                            [first, i32, [trunc, i32, ['xor', sb, ['$x5', rc, r]]]],
                            [w0, i32, [trunc, i32, ['xor', [zext, i64, [load, i32, rk, po]], [zext, i64, first]]]],
                            [w1, i32, [trunc, i32, ['xor', [zext, i64, [load, i32, rk, ['+', po, 4]]], [zext, i64, w0]]]],
                            [w2, i32, [trunc, i32, ['xor', [zext, i64, [load, i32, rk, ['+', po, 8]]], [zext, i64, w1]]]],
                            [w3, i32, [trunc, i32, ['xor', [zext, i64, [load, i32, rk, ['+', po, 12]]], [zext, i64, w2]]]]
                        ],
                        [store, i32, rk, no, w0],
                        [store, i32, rk, ['+', no, 4], w1],
                        [store, i32, rk, ['+', no, 8], w2],
                        [store, i32, rk, ['+', no, 12], w3]
                    ],
                    ['$x23', r, 1]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_aes256_expand_sw",
        [[kp, i64], [rk, ptr]],
        '->',
        nil,
        [attrs, noguard, 'no-tc'],
        [
            'let',
            [[rc, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_aes_rcon"]]]]],
            [memcpy, rk, ['i64->ptr', kp], 32],
            [
                '$x9',
                [i, 8],
                [
                    while,
                    ['<', i, 60],
                    [
                        '$x8',
                        [
                            prev,
                            [zext, i64, [load, i32, rk, ['*', ['-', i, 1], 4]]],
                            m,
                            ['and', i, 7],
                            rot,
                            ['or', [shr, prev, 8], [shl, prev, 24]],
                            tw,
                            [
                                '$x13',
                                m,
                                ['xor', [call, "rt_w1d_aes_sub_bytes", rot], ['$x5', rc, ['-', [shr, i, 3], 1]]],
                                ['if', ['==', m, 4], [call, "rt_w1d_aes_sub_bytes", prev], prev]
                            ]
                        ],
                        [
                            store,
                            i32,
                            rk,
                            ['*', i, 4],
                            [trunc, i32, ['xor', [zext, i64, [load, i32, rk, ['*', ['-', i, 8], 4]]], tw]]
                        ]
                    ],
                    ['$x23', i, 1]
                ]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_aes_pack1",
        [[bp, i64], [pl, ptr], [sh, i64]],
        '->',
        nil,
        [attrs, noguard, 'no-tc'],
        [
            'let*',
            [
                [p, ptr, ['i64->ptr', bp]],
                [
                    '$x2',
                    w0,
                    [zext, i64, [load, i32, p, 0]],
                    w1,
                    [zext, i64, [load, i32, p, 4]],
                    w2,
                    [zext, i64, [load, i32, p, 8]],
                    w3,
                    [zext, i64, [load, i32, p, 12]],
                    m,
                    16843009,
                    k,
                    0
                ]
            ],
            [
                while,
                ['<', k, 8],
                [
                    '$x8',
                    [
                        x,
                        [
                            'or',
                            ['or', ['and', [shr, w0, k], m], [shl, ['and', [shr, w1, k], m], 1]],
                            ['or', [shl, ['and', [shr, w2, k], m], 2], [shl, ['and', [shr, w3, k], m], 3]]
                        ],
                        y,
                        ['and', ['or', x, [shr, x, 4]], 16711935],
                        g,
                        ['and', ['or', y, [shr, y, 8]], 65535],
                        o,
                        [shl, k, 3]
                    ],
                    ['$x13', sh, [store, i64, pl, o, g], [store, i64, pl, o, ['or', [load, i64, pl, o], [shl, g, sh]]]]
                ],
                ['$x23', k, 1]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_aes_unpack1",
        [[pl, ptr], ['$x7', sh, op]],
        '->',
        nil,
        [attrs, noguard, 'no-tc'],
        [
            'let',
            [[dst, ptr, ['i64->ptr', op]], ['$x2', w0, 0, w1, 0, w2, 0, w3, 0, m, 16843009, k, 0]],
            [
                while,
                ['<', k, 8],
                [
                    '$x8',
                    [
                        p,
                        ['and', [shr, [load, i64, pl, [shl, k, 3]], sh], 65535],
                        u,
                        ['or', ['and', p, 255], [shl, ['and', p, 65280], 8]],
                        x,
                        ['or', ['and', u, 983055], [shl, ['and', u, 15728880], 4]]
                    ],
                    [
                        '$x10',
                        w0,
                        ['or', w0, [shl, ['and', x, m], k]],
                        w1,
                        ['or', w1, [shl, ['and', [shr, x, 1], m], k]],
                        w2,
                        ['or', w2, [shl, ['and', [shr, x, 2], m], k]],
                        w3,
                        ['or', w3, [shl, ['and', [shr, x, 3], m], k]]
                    ]
                ],
                ['$x23', k, 1]
            ],
            [store, i32, dst, 0, [trunc, i32, w0]],
            [store, i32, dst, 4, [trunc, i32, w1]],
            [store, i32, dst, 8, [trunc, i32, w2]],
            [store, i32, dst, 12, [trunc, i32, w3]]
        ]
    ],
    [
        routine,
        "rt_w1d_aes_pack_rk",
        [[rk, ptr], [nr, i64], [rkp, ptr]],
        '->',
        nil,
        [attrs, noguard, 'no-tc'],
        [
            '$x9',
            [r, 0, m, 16843009],
            [
                while,
                ['<=', r, nr],
                [
                    '$x8',
                    [
                        rp,
                        [shl, r, 4],
                        dp,
                        [shl, r, 6],
                        w0,
                        [zext, i64, [load, i32, rk, rp]],
                        w1,
                        [zext, i64, [load, i32, rk, ['+', rp, 4]]],
                        w2,
                        [zext, i64, [load, i32, rk, ['+', rp, 8]]],
                        w3,
                        [zext, i64, [load, i32, rk, ['+', rp, 12]]],
                        k,
                        0
                    ],
                    [
                        while,
                        ['<', k, 8],
                        [
                            '$x8',
                            [
                                x,
                                [
                                    'or',
                                    ['or', ['and', [shr, w0, k], m], [shl, ['and', [shr, w1, k], m], 1]],
                                    ['or', [shl, ['and', [shr, w2, k], m], 2], [shl, ['and', [shr, w3, k], m], 3]]
                                ],
                                y,
                                ['and', ['or', x, [shr, x, 4]], 16711935],
                                g,
                                ['and', ['or', y, [shr, y, 8]], 65535]
                            ],
                            [store, i64, rkp, ['+', dp, [shl, k, 3]], ['*', g, 281479271743489]]
                        ],
                        ['$x23', k, 1]
                    ]
                ],
                ['$x23', r, 1]
            ]
        ]
    ],
    [
        routine,
        "rt_w1d_aes_enc_sw",
        [[rk, ptr], ['$x7', nr, inp, outp]],
        '->',
        nil,
        [attrs, noguard, 'no-tc'],
        [
            'let',
            [[rkp, ptr, [alloca, 960]], [pl, ptr, [alloca, 64]]],
            ['call-void', "rt_w1d_aes_pack_rk", rk, nr, rkp],
            ['call-void', "rt_w1d_aes_pack1", inp, pl, 0],
            ['call-void', "rt_w1d_aes_enc_planes", rkp, nr, pl],
            ['call-void', "rt_w1d_aes_unpack1", pl, 0, outp],
            ['call-void', "rt_w1d_aead_zero_buf", pl, 64],
            ['call-void', "rt_w1d_aead_zero_buf", rkp, 960]
        ]
    ],
    [
        routine,
        "rt_w1d_aes_ecb_enc_sw_run",
        [['$x7', kp, nr, bp, op]],
        '->',
        nil,
        [attrs, noguard, 'no-tc', noinline],
        [
            'let',
            [[rk, ptr, [alloca, 240]]],
            [
                'if',
                ['==', nr, 14],
                ['call-void', "rt_w1d_aes256_expand_sw", kp, rk],
                ['call-void', "rt_w1d_aes128_expand_sw", kp, rk]
            ],
            ['call-void', "rt_w1d_aes_enc_sw", rk, nr, bp, op],
            ['call-void', "rt_w1d_aead_zero_buf", rk, 240]
        ]
    ]
])]].

%% Portable GHASH helpers and buffer wipe (`rt_w1d_ghash_mul_sw`, `rt_w1d_ghash_update_sw`, `rt_w1d_gcm_tag_sw`, `rt_w1d_aead_zero_buf`).
% local
xa_air_rt_w1d_aead_ghash_sw() ->
    [
        [
            routine,
            "rt_w1d_ghash_mul_sw",
            [[x, ptr], [h, ptr]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                '$x8',
                [
                    xh,
                    [load, i64, x, 0],
                    xl,
                    [load, i64, x, 8],
                    vh,
                    [load, i64, h, 0],
                    vl,
                    [load, i64, h, 8],
                    zh,
                    0,
                    zl,
                    0,
                    i,
                    0
                ],
                [
                    while,
                    ['<', i, 128],
                    [
                        '$x8',
                        [
                            bit,
                            ['if', ['<', i, 64], ['$x21', xh, ['-', 63, i], 1], ['$x21', xl, ['-', 127, i], 1]],
                            mask,
                            ['-', 0, bit]
                        ],
                        ['$x10', zh, ['xor', zh, ['and', vh, mask]], zl, ['xor', zl, ['and', vl, mask]]],
                        [
                            '$x8',
                            [lsb, ['and', vl, 1], rm, ['-', 0, lsb]],
                            [
                                '$x10',
                                vl,
                                ['$x20', [shr, vl, 1], vh, 63],
                                vh,
                                ['xor', [shr, vh, 1], ['and', rm, -2233785415175766016]]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                ['$x3', x, 0, zh, 8, zl]
            ]
        ],
        [
            routine,
            "rt_w1d_ghash_update_sw",
            [[x, ptr], [h, ptr], ['$x7', bp, blen]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[pos, i64, 0], [tmp, ptr, [alloca, 16]]],
                [
                    while,
                    ['<=', ['+', pos, 16], blen],
                    [
                        'let*',
                        [
                            [p, ptr, ['i64->ptr', ['+', bp, pos]]],
                            ['$x2', bh, [bswap64, [load, i64, p, 0]], bl, [bswap64, [load, i64, p, 8]]]
                        ],
                        ['$x3', x, 0, ['xor', [load, i64, x, 0], bh], 8, ['xor', [load, i64, x, 8], bl]],
                        ['call-void', "rt_w1d_ghash_mul_sw", x, h]
                    ],
                    ['set!', pos, ['+', pos, 16]]
                ],
                [
                    'if',
                    ['<', pos, blen],
                    [
                        'let',
                        [['rem', i64, ['and', ['-', blen, pos], 15]], [sp, ptr, ['i64->ptr', ['+', bp, pos]]], [i, i64, 0]],
                        ['$x3', tmp, 0, 0, 8, 0],
                        [while, ['<', i, 'rem'], [store, i8, tmp, i, [load, i8, sp, i]], ['set!', i, ['+', i, 1]]],
                        [
                            '$x3',
                            x,
                            0,
                            ['xor', [load, i64, x, 0], [bswap64, [load, i64, tmp, 0]]],
                            8,
                            ['xor', [load, i64, x, 8], [bswap64, [load, i64, tmp, 8]]]
                        ],
                        ['call-void', "rt_w1d_ghash_mul_sw", x, h]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_gcm_tag_sw",
            [[x, ptr], [h, ptr], [ej0, ptr], ['$x7', alen, ilen], [tp, ptr]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                '$x3',
                x,
                0,
                ['xor', [load, i64, x, 0], [shl, alen, 3]],
                8,
                ['xor', [load, i64, x, 8], [shl, ilen, 3]]
            ],
            ['call-void', "rt_w1d_ghash_mul_sw", x, h],
            [
                '$x3',
                tp,
                0,
                ['xor', [bswap64, [load, i64, x, 0]], [load, i64, ej0, 0]],
                8,
                ['xor', [bswap64, [load, i64, x, 8]], [load, i64, ej0, 8]]
            ]
        ],
        [
            routine,
            "rt_w1d_aead_zero_buf",
            [[p, ptr], [n, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [base, ['ptr->i64', p], i, 0],
                [
                    while,
                    ['<', i, n],
                    ['store-rel', i64, ['i64->ptr', ['+', base, i]], 0, 0],
                    ['set!', i, ['+', i, 8]]
                ]
            ],
            [fence]
        ]
    ].

%% Portable AES-128/256-GCM fallback (`rt_w1d_aes_gcm_sw`), supporting 12-byte and SP 800-38D §7.1 arbitrary-length IVs.
% local
xa_air_rt_w1d_aead_gcm_sw() ->
    [
        [
            routine,
            "rt_w1d_aes_gcm_sw_core",
            [[rkp, ptr], [h, ptr], [ctx, ptr], [nr, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc', noinline],
            [
                'let*',
                [
                    [np, i64, [load, i64, ctx, 8]],
                    [ap, i64, [load, i64, ctx, 16]],
                    [alen, i64, [load, i64, ctx, 24]],
                    [inp, i64, [load, i64, ctx, 32]],
                    [ilen, i64, [load, i64, ctx, 40]],
                    [outp, i64, [load, i64, ctx, 48]],
                    [tagp, i64, [load, i64, ctx, 56]],
                    [isdec, i64, [load, i64, ctx, 64]],
                    [nlen, i64, [load, i64, ctx, 80]],
                    [x, ptr, [alloca, 16]],
                    [j0, ptr, [alloca, 16]],
                    [ej0, ptr, [alloca, 16]],
                    [ks, ptr, [alloca, 16]],
                    [pl, ptr, [alloca, 64]]
                ],
                [
                    'if',
                    ['==', nlen, 12],
                    [progn, [memcpy, j0, ['i64->ptr', np], 12], [store, i32, j0, 12, [bswap32, [trunc, i32, 1]]]],
                    [
                        progn,
                        [store, i64, x, 0, 0],
                        [store, i64, x, 8, 0],
                        ['call-void', "rt_w1d_ghash_update_sw", x, h, np, nlen],
                        [store, i64, x, 8, ['xor', [load, i64, x, 8], [shl, nlen, 3]]],
                        ['call-void', "rt_w1d_ghash_mul_sw", x, h],
                        [store, i64, j0, 0, [bswap64, [load, i64, x, 0]]],
                        [store, i64, j0, 8, [bswap64, [load, i64, x, 8]]]
                    ]
                ],
                ['call-void', "rt_w1d_aes_pack1", ['ptr->i64', j0], pl, 0],
                ['call-void', "rt_w1d_aes_enc_planes", rkp, nr, pl],
                ['call-void', "rt_w1d_aes_unpack1", pl, 0, ['ptr->i64', ej0]],
                [store, i64, x, 0, 0],
                [store, i64, x, 8, 0],
                ['call-void', "rt_w1d_ghash_update_sw", x, h, ap, alen],
                [
                    'let',
                    [[ok, i64, 1]],
                    [
                        'if',
                        ['!=', isdec, 0],
                        [
                            'let',
                            [[tag, ptr, [alloca, 16]]],
                            ['call-void', "rt_w1d_ghash_update_sw", x, h, inp, ilen],
                            ['call-void', "rt_w1d_gcm_tag_sw", x, h, ej0, alen, ilen, tag],
                            ['set!', ok, [call, "rt_w1d_aead_tag_eq", ['ptr->i64', tag], tagp]],
                            ['call-void', "rt_w1d_aead_zero_buf", tag, 16]
                        ]
                    ],
                    [
                        'let',
                        [
                            [mask, i64, ['-', 0, ok]],
                            [keep, i64, ['if', ['==', isdec, 2], ['xor', ['-', 0, ok], -1], 0]],
                            [ctr, i64, ['and', ['+', [zext, i64, [bswap32, [load, i32, j0, 12]]], 1], 4294967295]],
                            [pos, i64, 0]
                        ],
                        [
                            while,
                            ['<', pos, ilen],
                            [store, i32, j0, 12, [bswap32, [trunc, i32, ctr]]],
                            ['set!', ctr, ['and', ['+', ctr, 1], 4294967295]],
                            ['call-void', "rt_w1d_aes_pack1", ['ptr->i64', j0], pl, 0],
                            ['call-void', "rt_w1d_aes_enc_planes", rkp, nr, pl],
                            ['call-void', "rt_w1d_aes_unpack1", pl, 0, ['ptr->i64', ks]],
                            [
                                'let',
                                [['rem', i64, ['-', ilen, pos]]],
                                [
                                    'if',
                                    ['>=', 'rem', 16],
                                    [
                                        'let',
                                        [[ip, ptr, ['i64->ptr', ['+', inp, pos]]], [op, ptr, ['i64->ptr', ['+', outp, pos]]]],
                                        [
                                            store,
                                            i64,
                                            op,
                                            0,
                                            [
                                                'or',
                                                ['and', ['xor', [load, i64, ip, 0], [load, i64, ks, 0]], mask],
                                                ['and', [load, i64, op, 0], keep]
                                            ]
                                        ],
                                        [
                                            store,
                                            i64,
                                            op,
                                            8,
                                            [
                                                'or',
                                                ['and', ['xor', [load, i64, ip, 8], [load, i64, ks, 8]], mask],
                                                ['and', [load, i64, op, 8], keep]
                                            ]
                                        ],
                                        ['set!', pos, ['+', pos, 16]]
                                    ],
                                    [
                                        'let',
                                        [[k, i64, 0]],
                                        [
                                            while,
                                            ['<', k, 'rem'],
                                            [
                                                'let*',
                                                [
                                                    [opk, ptr, ['i64->ptr', ['+', outp, ['+', pos, k]]]],
                                                    [
                                                        ptb,
                                                        i64,
                                                        [
                                                            'and',
                                                            [
                                                                'xor',
                                                                [zext, i64, [load, i8, ['i64->ptr', ['+', inp, ['+', pos, k]]], 0]],
                                                                [zext, i64, [load, i8, ks, k]]
                                                            ],
                                                            mask
                                                        ]
                                                    ]
                                                ],
                                                [store, i8, opk, 0, [trunc, i8, ['or', ptb, ['and', [zext, i64, [load, i8, opk, 0]], keep]]]]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ],
                                        ['set!', pos, ilen]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['if', ['and', ['!=', isdec, 0], ['>', ilen, 0]], [fence]],
                    [
                        'if',
                        ['==', isdec, 0],
                        [
                            progn,
                            ['call-void', "rt_w1d_ghash_update_sw", x, h, outp, ilen],
                            ['call-void', "rt_w1d_gcm_tag_sw", x, h, ej0, alen, ilen, ['i64->ptr', tagp]]
                        ]
                    ],
                    ['call-void', "rt_w1d_aead_zero_buf", pl, 64],
                    ['call-void', "rt_w1d_aead_zero_buf", x, 16],
                    ['call-void', "rt_w1d_aead_zero_buf", j0, 16],
                    ['call-void', "rt_w1d_aead_zero_buf", ej0, 16],
                    ['call-void', "rt_w1d_aead_zero_buf", ks, 16],
                    [ret, ok]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_aes_gcm_sw_inner",
            [[ctx, ptr], [nr, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc', noinline],
            [
                'let',
                [
                    [kp, i64, [load, i64, ctx, 0]],
                    [rk, ptr, [alloca, 240]],
                    [rkp, ptr, [alloca, 960]],
                    [pl, ptr, [alloca, 64]],
                    [hraw, ptr, [alloca, 16]],
                    [h, ptr, [alloca, 16]]
                ],
                [
                    'if',
                    ['==', nr, 14],
                    ['call-void', "rt_w1d_aes256_expand_sw", kp, rk],
                    ['call-void', "rt_w1d_aes128_expand_sw", kp, rk]
                ],
                ['call-void', "rt_w1d_aes_pack_rk", rk, nr, rkp],
                [store, i64, hraw, 0, 0],
                [store, i64, hraw, 8, 0],
                ['call-void', "rt_w1d_aes_pack1", ['ptr->i64', hraw], pl, 0],
                ['call-void', "rt_w1d_aes_enc_planes", rkp, nr, pl],
                ['call-void', "rt_w1d_aes_unpack1", pl, 0, ['ptr->i64', hraw]],
                [store, i64, h, 0, [bswap64, [load, i64, hraw, 0]]],
                [store, i64, h, 8, [bswap64, [load, i64, hraw, 8]]],
                [
                    'let',
                    [[ok, i64, [call, "rt_w1d_aes_gcm_sw_core", rkp, h, ctx, nr]]],
                    ['call-void', "rt_w1d_aead_zero_buf", rk, 240],
                    ['call-void', "rt_w1d_aead_zero_buf", rkp, 960],
                    ['call-void', "rt_w1d_aead_zero_buf", pl, 64],
                    ['call-void', "rt_w1d_aead_zero_buf", hraw, 16],
                    ['call-void', "rt_w1d_aead_zero_buf", h, 16],
                    [ret, ok]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_aes_gcm_sw",
            [[ctx, ptr], [nr, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                '$x9',
                [ok, [call, "rt_w1d_aes_gcm_sw_inner", ctx, nr]],
                ['call-void', "rt_w1d_aes_scrub_stack"],
                [ret, ok]
            ]
        ]
    ].

%% Build one ChaCha20 quarter-round `(a b c d)` statement sequence for `rt_w1d_chacha20_block_sw`.
% local
xa_air_rt_w1d_cc_qr(A, B, C, D) ->
    [
        ['set!', A, ['+', A, B]],
        ['set!', D, [rotr32, ['xor', D, A], 16]],
        ['set!', C, ['+', C, D]],
        ['set!', B, [rotr32, ['xor', B, C], 20]],
        ['set!', A, ['+', A, B]],
        ['set!', D, [rotr32, ['xor', D, A], 24]],
        ['set!', C, ['+', C, D]],
        ['set!', B, [rotr32, ['xor', B, C], 25]]
    ].

%% Build all 8 quarter-rounds of one ChaCha20 double-round onto `acc`.
% local
xa_air_rt_w1d_cc_qrs(Qs, Acc) ->
    case (Qs =:= nil orelse Qs =:= []) of
        true -> Acc;
        false ->
            xa_air_rt_w1d_cc_qrs(
                al_cdr(Qs),
                xa_append_fast(
                    Acc,
                    xa_air_rt_w1d_cc_qr(
                        al_nth(0, al_car(Qs)),
                        al_nth(1, al_car(Qs)),
                        al_nth(2, al_car(Qs)),
                        al_nth(3, al_car(Qs))
                    )
                )
            )
    end.

%% Build the 16 ChaCha20 feed-forward `(store i32 out64 ...)` statements for indices `i..15`.
% local
xa_air_rt_w1d_cc_ff(Xs, Ss, I, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rt_w1d_cc_ff(
                al_cdr(Xs),
                al_cdr(Ss),
                (I + 4),
                al_cons([store, i32, out64, I, [trunc, i32, ['+', al_car(Xs), al_car(Ss)]]], Acc)
            )
    end.

%% Build `rt_w1d_chacha20_xor_sw` (`open-p = nil`) or branchless masked `rt_w1d_chacha20_xor_open_sw` (`open-p = t`,
%% where `mask` = `-1` writes plaintext, `0` zeroes `outp`, `1` preserves `outp` untouched for verify-first `noclobb`).
% local
xa_air_rt_w1d_cc_xor_one(OpenP) ->
    W64 = ['xor', [load, i64, ['i64->ptr', ['+', inp, ['+', pos, j]]], 0], [load, i64, ks, j]],
    W8 = [
        'xor',
        [zext, i64, [load, i8, ['i64->ptr', ['+', inp, ['+', pos, k]]], 0]],
        [zext, i8, [load, i8, ks, k]]
    ],
    V64 = case al_truthy(OpenP) of
        true -> ['or', ['and', W64, m], ['and', [load, i64, ['i64->ptr', ['+', outp, ['+', pos, j]]], 0], keep]];
        false -> W64
    end,
    V8 = [
        trunc,
        i8,
        case al_truthy(OpenP) of
            true ->
                [
                    'or',
                    ['and', W8, m],
                    ['and', [zext, i64, [load, i8, ['i64->ptr', ['+', outp, ['+', pos, k]]], 0]], keep]
                ];
            false -> W8
        end
    ],
    Tail = case al_truthy(OpenP) of
        true -> [['if', ['>', ilen, 0], [fence]], ['call-void', "rt_w1d_aead_zero_buf", ks, 64]];
        false -> [['call-void', "rt_w1d_aead_zero_buf", ks, 64]]
    end,
    [
        routine,
        case al_truthy(OpenP) of
            true -> "rt_w1d_chacha20_xor_open_sw";
            false -> "rt_w1d_chacha20_xor_sw"
        end,
        case al_truthy(OpenP) of
            true -> [[kp, i64], [np, i64], [inp, i64], [ilen, i64], [outp, i64], [mask, i64]];
            false -> [[kp, i64], [np, i64], [ctr, i64], [inp, i64], [ilen, i64], [outp, i64]]
        end,
        '->',
        nil,
        [attrs, noguard, 'no-tc'],
        ['let*' | [case al_truthy(OpenP) of
            true ->
                [
                    [ks, ptr, [alloca, 64]],
                    [m, i64, [sar, mask, 63]],
                    [keep, i64, ['and', ['xor', m, -1], ['-', 0, ['and', mask, 1]]]],
                    [ctr, i64, 1],
                    [pos, i64, 0]
                ];
            false -> [[ks, ptr, [alloca, 64]], [pos, i64, 0]]
        end | al_cons([
            while,
            ['<', pos, ilen],
            ['call-void', "rt_w1d_chacha20_block_sw", kp, np, ctr, ks],
            ['set!', ctr, ['and', ['+', ctr, 1], 4294967295]],
            [
                'let',
                [['rem', i64, ['-', ilen, pos]]],
                [
                    'if',
                    ['>=', 'rem', 64],
                    [
                        'let',
                        [[j, i64, 0]],
                        [
                            while,
                            ['<', j, 64],
                            [store, i64, ['i64->ptr', ['+', outp, ['+', pos, j]]], 0, V64],
                            ['set!', j, ['+', j, 8]]
                        ],
                        ['set!', pos, ['+', pos, 64]]
                    ],
                    [
                        'let',
                        [[k, i64, 0]],
                        [
                            while,
                            ['<', k, 'rem'],
                            [store, i8, ['i64->ptr', ['+', outp, ['+', pos, k]]], 0, V8],
                            ['set!', k, ['+', k, 1]]
                        ],
                        ['set!', pos, ilen]
                    ]
                ]
            ]
        ], Tail)]]
    ].

%% Portable RFC 8439 ChaCha20 1-block and XOR stream routines (`rt_w1d_chacha20_block_sw`, `rt_w1d_chacha20_xor[_open]_sw`).
% local
xa_air_rt_w1d_aead_chacha_sw() ->
    Xs = [x0, x1, x2, x3, x4, x5, x6, x7, x8, x9, x10, x11, x12, x13, x14, x15],
    Ss = [s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, s10, s11, s12, s13, s14, s15],
    Qrs = xa_air_rt_w1d_cc_qrs(
        [
            [x0, x4, x8, x12],
            [x1, x5, x9, x13],
            [x2, x6, x10, x14],
            [x3, x7, x11, x15],
            [x0, x5, x10, x15],
            [x1, x6, x11, x12],
            [x2, x7, x8, x13],
            [x3, x4, x9, x14]
        ],
        nil
    ),
    [
        [
            routine,
            "rt_w1d_chacha20_block_sw",
            [[kp, i64], [np, i64], [ctr, i64], [out64, ptr]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['let*' | [[
                [k, ptr, ['i64->ptr', kp]],
                [n, ptr, ['i64->ptr', np]],
                [s0, i64, 1634760805],
                [s1, i64, 857760878],
                [s2, i64, 2036477234],
                [s3, i64, 1797285236],
                [s4, i64, [zext, i64, [load, i32, k, 0]]],
                [s5, i64, [zext, i64, [load, i32, k, 4]]],
                [s6, i64, [zext, i64, [load, i32, k, 8]]],
                [s7, i64, [zext, i64, [load, i32, k, 12]]],
                [s8, i64, [zext, i64, [load, i32, k, 16]]],
                [s9, i64, [zext, i64, [load, i32, k, 20]]],
                [s10, i64, [zext, i64, [load, i32, k, 24]]],
                [s11, i64, [zext, i64, [load, i32, k, 28]]],
                [s12, i64, ctr],
                [s13, i64, [zext, i64, [load, i32, n, 0]]],
                [s14, i64, [zext, i64, [load, i32, n, 4]]],
                [s15, i64, [zext, i64, [load, i32, n, 8]]],
                [x0, i64, s0],
                [x1, i64, s1],
                [x2, i64, s2],
                [x3, i64, s3],
                [x4, i64, s4],
                [x5, i64, s5],
                [x6, i64, s6],
                [x7, i64, s7],
                [x8, i64, s8],
                [x9, i64, s9],
                [x10, i64, s10],
                [x11, i64, s11],
                [x12, i64, s12],
                [x13, i64, s13],
                [x14, i64, s14],
                [x15, i64, s15],
                [r, i64, 0]
            ] | al_cons([while | al_cons(['<', r, 10], xa_append_fast(Qrs, [['set!', r, ['+', r, 1]]]))], xa_air_rt_w1d_cc_ff(Xs, Ss, 0, nil))]]
        ],
        xa_air_rt_w1d_cc_xor_one(nil),
        xa_air_rt_w1d_cc_xor_one(true)
    ].

%% Fast constant-time 5x26-bit Poly1305 (Donna layout) for RFC 8439 AEAD MAC.
% local
xa_air_rt_w1d_aead_poly1305() ->
    [
        [
            routine,
            "rt_w1d_poly1305_blk",
            [[st, ptr], ['$x7', bp, hibit]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', bp]],
                    [
                        '$x2',
                        t0,
                        [zext, i64, [load, i32, p, 0]],
                        t1,
                        [zext, i64, [load, i32, p, 4]],
                        t2,
                        [zext, i64, [load, i32, p, 8]],
                        t3,
                        [zext, i64, [load, i32, p, 12]],
                        h0,
                        ['+', [load, i64, st, 0], ['and', t0, 67108863]],
                        h1,
                        ['+', [load, i64, st, 8], ['and', ['or', [shr, t0, 26], [shl, t1, 6]], 67108863]],
                        h2,
                        ['+', [load, i64, st, 16], ['and', ['or', [shr, t1, 20], [shl, t2, 12]], 67108863]],
                        h3,
                        ['+', [load, i64, st, 24], ['and', ['or', [shr, t2, 14], [shl, t3, 18]], 67108863]],
                        h4,
                        ['+', [load, i64, st, 32], ['or', [shr, t3, 8], hibit]],
                        r0,
                        [load, i64, st, 40],
                        r1,
                        [load, i64, st, 48],
                        r2,
                        [load, i64, st, 56],
                        r3,
                        [load, i64, st, 64],
                        r4,
                        [load, i64, st, 72],
                        s1,
                        [load, i64, st, 80],
                        s2,
                        [load, i64, st, 88],
                        s3,
                        [load, i64, st, 96],
                        s4,
                        [load, i64, st, 104],
                        d0,
                        [
                            '+',
                            ['+', ['*', h0, r0], ['*', h1, s4]],
                            ['+', ['+', ['*', h2, s3], ['*', h3, s2]], ['*', h4, s1]]
                        ],
                        d1,
                        [
                            '+',
                            ['+', ['*', h0, r1], ['*', h1, r0]],
                            ['+', ['+', ['*', h2, s4], ['*', h3, s3]], ['*', h4, s2]]
                        ],
                        d2,
                        [
                            '+',
                            ['+', ['*', h0, r2], ['*', h1, r1]],
                            ['+', ['+', ['*', h2, r0], ['*', h3, s4]], ['*', h4, s3]]
                        ],
                        d3,
                        [
                            '+',
                            ['+', ['*', h0, r3], ['*', h1, r2]],
                            ['+', ['+', ['*', h2, r1], ['*', h3, r0]], ['*', h4, s4]]
                        ],
                        d4,
                        [
                            '+',
                            ['+', ['*', h0, r4], ['*', h1, r3]],
                            ['+', ['+', ['*', h2, r2], ['*', h3, r1]], ['*', h4, r0]]
                        ],
                        c,
                        [shr, d0, 26]
                    ]
                ],
                ['set!', h0, ['and', d0, 67108863]],
                ['$x23', d1, c],
                ['$x10', c, [shr, d1, 26], h1, ['and', d1, 67108863]],
                ['$x23', d2, c],
                ['$x10', c, [shr, d2, 26], h2, ['and', d2, 67108863]],
                ['$x23', d3, c],
                ['$x10', c, [shr, d3, 26], h3, ['and', d3, 67108863]],
                ['$x23', d4, c],
                ['$x10', c, [shr, d4, 26], h4, ['and', d4, 67108863]],
                ['$x23', h0, ['*', c, 5]],
                ['$x10', c, [shr, h0, 26], h0, ['and', h0, 67108863]],
                ['$x23', h1, c],
                ['$x3', st, 0, h0, 8, h1, 16, h2, 24, h3, 32, h4]
            ]
        ],
        [
            routine,
            "rt_w1d_poly1305_padded",
            [[st, ptr], ['$x7', bp, blen]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[pos, i64, 0], [tmp, ptr, [alloca, 16]]],
                [
                    while,
                    ['<=', ['+', pos, 16], blen],
                    ['call-void', "rt_w1d_poly1305_blk", st, ['+', bp, pos], 16777216],
                    ['$x23', pos, 16]
                ],
                [
                    'if',
                    ['<', pos, blen],
                    [
                        'let',
                        [['rem', i64, ['and', ['-', blen, pos], 15]], [sp, ptr, ['i64->ptr', ['+', bp, pos]]], [i, i64, 0]],
                        ['$x3', tmp, 0, 0, 8, 0],
                        [while, ['<', i, 'rem'], [store, i8, tmp, i, [load, i8, sp, i]], ['$x23', i, 1]],
                        ['call-void', "rt_w1d_poly1305_blk", st, ['ptr->i64', tmp], 16777216]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_poly1305_aead",
            [[otk, ptr], ['$x7', ap, alen, cp, clen, tagp]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [st, ptr, [alloca, 128]],
                    [lb, ptr, [alloca, 16]],
                    [
                        '$x2',
                        t0,
                        ['and', [zext, i64, [load, i32, otk, 0]], 268435455],
                        t1,
                        ['and', [zext, i64, [load, i32, otk, 4]], 268435452],
                        t2,
                        ['and', [zext, i64, [load, i32, otk, 8]], 268435452],
                        t3,
                        ['and', [zext, i64, [load, i32, otk, 12]], 268435452],
                        r0,
                        ['and', t0, 67108863],
                        r1,
                        ['and', ['or', [shr, t0, 26], [shl, t1, 6]], 67108863],
                        r2,
                        ['and', ['or', [shr, t1, 20], [shl, t2, 12]], 67108863],
                        r3,
                        ['and', ['or', [shr, t2, 14], [shl, t3, 18]], 67108863],
                        r4,
                        [shr, t3, 8]
                    ]
                ],
                [
                    '$x3',
                    st,
                    0,
                    0,
                    8,
                    0,
                    16,
                    0,
                    24,
                    0,
                    32,
                    0,
                    40,
                    r0,
                    48,
                    r1,
                    56,
                    r2,
                    64,
                    r3,
                    72,
                    r4,
                    80,
                    ['*', r1, 5],
                    88,
                    ['*', r2, 5],
                    96,
                    ['*', r3, 5],
                    104,
                    ['*', r4, 5]
                ],
                ['call-void', "rt_w1d_poly1305_padded", st, ap, alen],
                ['call-void', "rt_w1d_poly1305_padded", st, cp, clen],
                ['$x3', lb, 0, alen, 8, clen],
                ['call-void', "rt_w1d_poly1305_blk", st, ['ptr->i64', lb], 16777216],
                [
                    '$x8',
                    [
                        h0,
                        [load, i64, st, 0],
                        h1,
                        [load, i64, st, 8],
                        h2,
                        [load, i64, st, 16],
                        h3,
                        [load, i64, st, 24],
                        h4,
                        [load, i64, st, 32],
                        c,
                        [shr, h1, 26]
                    ],
                    ['set!', h1, ['and', h1, 67108863]],
                    ['$x23', h2, c],
                    ['$x10', c, [shr, h2, 26], h2, ['and', h2, 67108863]],
                    ['$x23', h3, c],
                    ['$x10', c, [shr, h3, 26], h3, ['and', h3, 67108863]],
                    ['$x23', h4, c],
                    ['$x10', c, [shr, h4, 26], h4, ['and', h4, 67108863]],
                    ['$x23', h0, ['*', c, 5]],
                    ['$x10', c, [shr, h0, 26], h0, ['and', h0, 67108863]],
                    ['$x23', h1, c],
                    [
                        '$x8',
                        [
                            g0,
                            ['+', h0, 5],
                            gc,
                            [shr, g0, 26],
                            g1,
                            ['+', h1, gc],
                            gc1,
                            [shr, g1, 26],
                            g2,
                            ['+', h2, gc1],
                            gc2,
                            [shr, g2, 26],
                            g3,
                            ['+', h3, gc2],
                            gc3,
                            [shr, g3, 26],
                            g4,
                            ['-', ['+', h4, gc3], 67108864],
                            mask,
                            ['-', [shr, g4, 63], 1],
                            nmask,
                            ['xor', mask, -1]
                        ],
                        [
                            '$x10',
                            h0,
                            ['or', ['and', h0, nmask], ['and', g0, ['and', mask, 67108863]]],
                            h1,
                            ['or', ['and', h1, nmask], ['and', g1, ['and', mask, 67108863]]],
                            h2,
                            ['or', ['and', h2, nmask], ['and', g2, ['and', mask, 67108863]]],
                            h3,
                            ['or', ['and', h3, nmask], ['and', g3, ['and', mask, 67108863]]],
                            h4,
                            ['or', ['and', h4, nmask], ['and', g4, mask]]
                        ],
                        [
                            'let*',
                            [
                                [
                                    '$x2',
                                    f0,
                                    ['+', ['and', ['or', h0, [shl, h1, 26]], 4294967295], [zext, i64, [load, i32, otk, 16]]],
                                    f1,
                                    [
                                        '+',
                                        ['+', ['and', ['or', [shr, h1, 6], [shl, h2, 20]], 4294967295], [zext, i64, [load, i32, otk, 20]]],
                                        [shr, f0, 32]
                                    ],
                                    f2,
                                    [
                                        '+',
                                        ['+', ['and', ['or', [shr, h2, 12], [shl, h3, 14]], 4294967295], [zext, i64, [load, i32, otk, 24]]],
                                        [shr, f1, 32]
                                    ],
                                    f3,
                                    [
                                        '+',
                                        ['+', ['and', ['or', [shr, h3, 18], [shl, h4, 8]], 4294967295], [zext, i64, [load, i32, otk, 28]]],
                                        [shr, f2, 32]
                                    ]
                                ],
                                [tp, ptr, ['i64->ptr', tagp]]
                            ],
                            [store, i32, tp, 0, [trunc, i32, f0]],
                            [store, i32, tp, 4, [trunc, i32, f1]],
                            [store, i32, tp, 8, [trunc, i32, f2]],
                            [store, i32, tp, 12, [trunc, i32, f3]]
                        ]
                    ],
                    ['call-void', "rt_w1d_aead_zero_buf", st, 128],
                    ['call-void', "rt_w1d_aead_zero_buf", lb, 16]
                ]
            ]
        ]
    ].

%% CT tag compare, GCM dispatch, and AES-128 ECB builtin entrypoint (`rt_w1d_aead_hw_flags` lives in `xa_air_rt_w1_data_zc_crypto.aln`).
% local
xa_air_rt_w1d_aead_aes_dispatch() ->
    [
        [
            routine,
            "rt_w1d_aead_tag_eq",
            [['$x7', a, b]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let*',
                [
                    [pa, ptr, ['i64->ptr', a]],
                    [pb, ptr, ['i64->ptr', b]],
                    [
                        d,
                        i64,
                        [
                            'or',
                            ['xor', [load, i64, pa, 0], [load, i64, pb, 0]],
                            ['xor', [load, i64, pa, 8], [load, i64, pb, 8]]
                        ]
                    ]
                ],
                [ret, [select, ['==', d, 0], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_w1d_aes_gcm_dispatch",
            [[ctx, ptr], [nr, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [store, i64, ctx, 72, [call, "rt_w1d_aead_hw_flags"]],
            [
                '$x12',
                ['and', [load, i64, ctx, 72], 2],
                [
                    'if',
                    ['==', nr, 14],
                    [ret, [call, "rt_aead_aes256_gcm_hw", ['ptr->i64', ctx]]],
                    [ret, [call, "rt_aead_aes128_gcm_hw", ['ptr->i64', ctx]]]
                ]
            ],
            [ret, [call, "rt_w1d_aes_gcm_sw", ctx, nr]]
        ],
        [
            routine,
            "rt_b_bytes_aes128_ecb_block",
            [[key, val], [blk, val]],
            '->',
            [val],
            [
                '$x9',
                [wk, ['val->i64', key], wb, ['val->i64', blk]],
                [
                    'if',
                    ['or', ['!=', ['and', wk, 7], 2], ['!=', ['and', wb, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wk, 2]], 8], 16],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_key"]], [ret, [nil]]]
                ],
                [
                    '$x11',
                    ['!=', [load, i64, ['i64->ptr', ['-', wb, 2]], 8], 16],
                    ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_blk"]],
                    [ret, [nil]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 1]],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", 16]],
                        [
                            '$x2',
                            kp,
                            ['+', ['-', ['val->i64', key], 2], 16],
                            bp,
                            ['+', ['-', ['val->i64', blk], 2], 16],
                            op,
                            ['+', ['-', ['val->i64', out], 2], 16],
                            fl,
                            [call, "rt_w1d_aead_hw_flags"]
                        ]
                    ],
                    [
                        'if',
                        ['!=', ['and', fl, 2], 0],
                        [
                            'let',
                            [[ctx, ptr, [alloca, 40]]],
                            ['$x3', ctx, 0, kp, 8, bp, 16, op, 24, 0, 32, 0],
                            ['$x9', [rc, [call, "rt_aead_aes128_ecb_hw", ['ptr->i64', ctx]]], ['set!', rc, rc]]
                        ],
                        [
                            progn,
                            ['call-void', "rt_w1d_aes_ecb_enc_sw_run", kp, 10, bp, op],
                            ['call-void', "rt_w1d_aes_scrub_stack"]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ]
    ].

%% Build shared `rt_w1d_aes_gcm_seal_k` (`open-p = nil`) or `rt_w1d_aes_gcm_open_k` (`open-p = t`).
% local
xa_air_rt_w1d_aead_gcm_k_one(OpenP) ->
    Body = case al_truthy(OpenP) of
        true ->
            [
                'let',
                [
                    [alen, i64, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                    [clen0, i64, [load, i64, ['i64->ptr', ['-', wp, 2]], 8]]
                ],
                ['if', ['or', ['<', clen0, 16], ['>', clen0, 68719476720]], [ret, [nil]]],
                [
                    'let',
                    [[clen, i64, ['-', clen0, 16]]],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', nlen, ['+', alen, clen]], 4]]]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", clen]],
                            [cp, i64, ['+', ['-', ['val->i64', src], 2], 16]],
                            [ctx, ptr, [alloca, 112]]
                        ],
                        [store, i64, ctx, 0, ['+', ['-', ['val->i64', key], 2], 16]],
                        [store, i64, ctx, 8, ['+', ['-', ['val->i64', nonce], 2], 16]],
                        [store, i64, ctx, 16, ['+', ['-', ['val->i64', aad], 2], 16]],
                        [store, i64, ctx, 24, alen],
                        [store, i64, ctx, 32, cp],
                        [store, i64, ctx, 40, clen],
                        [store, i64, ctx, 48, ['+', ['-', ['val->i64', out], 2], 16]],
                        [store, i64, ctx, 56, ['+', cp, clen]],
                        [store, i64, ctx, 64, 1],
                        [store, i64, ctx, 80, nlen],
                        [store, i64, ctx, 88, 0],
                        [store, i64, ctx, 96, 0],
                        [store, i64, ctx, 104, 0],
                        [
                            'if',
                            ['==', [call, "rt_w1d_aes_gcm_dispatch", ctx, ['if', ['==', klen, 32], 14, 10]], 1],
                            [ret, out],
                            [ret, [nil]]
                        ]
                    ]
                ]
            ];
        false ->
            [
                'let',
                [
                    [alen, i64, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                    [plen, i64, [load, i64, ['i64->ptr', ['-', wp, 2]], 8]]
                ],
                [
                    'if',
                    ['>', plen, 68719476704],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_too_long"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', nlen, ['+', alen, plen]], 4]]]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", ['+', plen, 16]]],
                        [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                        [ctx, ptr, [alloca, 112]]
                    ],
                    [store, i64, ctx, 0, ['+', ['-', ['val->i64', key], 2], 16]],
                    [store, i64, ctx, 8, ['+', ['-', ['val->i64', nonce], 2], 16]],
                    [store, i64, ctx, 16, ['+', ['-', ['val->i64', aad], 2], 16]],
                    [store, i64, ctx, 24, alen],
                    [store, i64, ctx, 32, ['+', ['-', ['val->i64', src], 2], 16]],
                    [store, i64, ctx, 40, plen],
                    [store, i64, ctx, 48, op],
                    [store, i64, ctx, 56, ['+', op, plen]],
                    [store, i64, ctx, 64, 0],
                    [store, i64, ctx, 80, nlen],
                    [store, i64, ctx, 88, 0],
                    [store, i64, ctx, 96, 0],
                    [store, i64, ctx, 104, 0],
                    [
                        'if',
                        ['==', [call, "rt_w1d_aes_gcm_dispatch", ctx, ['if', ['==', klen, 32], 14, 10]], 1],
                        [ret, out],
                        [ret, [nil]]
                    ]
                ]
            ]
    end,
    [
        routine,
        case al_truthy(OpenP) of
            true -> "rt_w1d_aes_gcm_open_k";
            false -> "rt_w1d_aes_gcm_seal_k"
        end,
        [[key, val], [nonce, val], [aad, val], [src, val], [klen, i64], [anyiv, i64]],
        '->',
        [val],
        [
            'let',
            [
                [wk, i64, ['val->i64', key]],
                [wn, i64, ['val->i64', nonce]],
                [wa, i64, ['val->i64', aad]],
                [wp, i64, ['val->i64', src]]
            ],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', wk, 7], 2],
                    ['or', ['!=', ['and', wn, 7], 2], ['or', ['!=', ['and', wa, 7], 2], ['!=', ['and', wp, 7], 2]]]
                ],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            [
                'if',
                ['!=', [load, i64, ['i64->ptr', ['-', wk, 2]], 8], klen],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_key"]], [ret, [nil]]]
            ],
            [
                'let',
                [[nlen, i64, [load, i64, ['i64->ptr', ['-', wn, 2]], 8]]],
                [
                    'if',
                    ['==', anyiv, 0],
                    [
                        'if',
                        ['!=', nlen, 12],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_nonce"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['or', ['<', nlen, 1], ['>', nlen, 268435456]],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_nonce"]], [ret, [nil]]]
                    ]
                ],
                Body
            ]
        ]
    ].

%% AES-128/256-GCM seal/open shared helpers and strict-12-byte plus SP 800-38D §7.1 arbitrary-IV entrypoints.
% local
xa_air_rt_w1d_aead_aes_builtins() ->
    [xa_air_rt_w1d_aead_gcm_k_one(nil) | al_cons(xa_air_rt_w1d_aead_gcm_k_one(true), [
    [
        routine,
        "rt_b_bytes_aes128_gcm_seal",
        [[k, val], [n, val], [a, val], [s, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_gcm_seal_k", k, n, a, s, 16, 0]
    ],
    [
        routine,
        "rt_b_bytes_aes128_gcm_open",
        [[k, val], [n, val], [a, val], [s, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_gcm_open_k", k, n, a, s, 16, 0]
    ],
    [
        routine,
        "rt_b_bytes_aes256_gcm_seal",
        [[k, val], [n, val], [a, val], [s, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_gcm_seal_k", k, n, a, s, 32, 0]
    ],
    [
        routine,
        "rt_b_bytes_aes256_gcm_open",
        [[k, val], [n, val], [a, val], [s, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_gcm_open_k", k, n, a, s, 32, 0]
    ],
    [
        routine,
        "rt_b_bytes_aes128_gcm_seal_iv",
        [[k, val], [n, val], [a, val], [s, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_gcm_seal_k", k, n, a, s, 16, 1]
    ],
    [
        routine,
        "rt_b_bytes_aes128_gcm_open_iv",
        [[k, val], [n, val], [a, val], [s, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_gcm_open_k", k, n, a, s, 16, 1]
    ],
    [
        routine,
        "rt_b_bytes_aes256_gcm_seal_iv",
        [[k, val], [n, val], [a, val], [s, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_gcm_seal_k", k, n, a, s, 32, 1]
    ],
    [
        routine,
        "rt_b_bytes_aes256_gcm_open_iv",
        [[k, val], [n, val], [a, val], [s, val]],
        '->',
        [val],
        [tailcall, "rt_w1d_aes_gcm_open_k", k, n, a, s, 32, 1]
    ]
])].

%% Build ChaCha20-Poly1305 builtin routine by attaching body for `open-p` onto header `hdr`.
% local
xa_air_rt_w1d_aead_cc_one(Hdr, OpenP) ->
    Body = case al_truthy(OpenP) of
        true ->
            [
                'let',
                [
                    [alen, i64, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                    [clen0, i64, [load, i64, ['i64->ptr', ['-', wp, 2]], 8]]
                ],
                ['if', ['or', ['<', clen0, 16], ['>', clen0, 274877906896]], [ret, [nil]]],
                [
                    'let',
                    [[clen, i64, ['-', clen0, 16]]],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', alen, clen], 5]]]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", clen]],
                            [kp, i64, ['+', ['-', ['val->i64', key], 2], 16]],
                            [np, i64, ['+', ['-', ['val->i64', nonce], 2], 16]],
                            [ap, i64, ['+', ['-', ['val->i64', aad], 2], 16]],
                            [cp, i64, ['+', ['-', ['val->i64', src], 2], 16]],
                            [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                            [otk, ptr, [alloca, 64]],
                            [tag, ptr, [alloca, 16]]
                        ],
                        [
                            'if',
                            ['!=', ['and', [call, "rt_w1d_aead_hw_flags"], 68], 0],
                            [
                                'let',
                                [[ctx, ptr, [alloca, 88]]],
                                ['call-void', "rt_w1d_cc_ctx_init", ctx, kp, np, ap, alen],
                                ['if', ['==', [call, "rt_w1d_cc_aead_hw", ctx, cp, clen, op, 1], 1], [ret, out], [ret, [nil]]]
                            ]
                        ],
                        ['call-void', "rt_w1d_chacha20_block_sw", kp, np, 0, otk],
                        ['call-void', "rt_w1d_poly1305_aead", otk, ap, alen, cp, clen, ['ptr->i64', tag]],
                        ['call-void', "rt_w1d_aead_zero_buf", otk, 64],
                        [
                            'if',
                            ['!=', [call, "rt_w1d_aead_tag_eq", ['ptr->i64', tag], ['+', cp, clen]], 1],
                            [progn, ['call-void', "rt_w1d_aead_zero_buf", tag, 16], [ret, [nil]]]
                        ],
                        ['call-void', "rt_w1d_aead_zero_buf", tag, 16],
                        ['if', ['>', clen, 0], ['call-void', "rt_w1d_chacha20_xor_sw", kp, np, 1, cp, clen, op]],
                        [ret, out]
                    ]
                ]
            ];
        false ->
            [
                'let',
                [
                    [alen, i64, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                    [plen, i64, [load, i64, ['i64->ptr', ['-', wp, 2]], 8]]
                ],
                [
                    'if',
                    ['>', plen, 274877906880],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_too_long"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, ['+', alen, plen], 5]]]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", ['+', plen, 16]]],
                        [kp, i64, ['+', ['-', ['val->i64', key], 2], 16]],
                        [np, i64, ['+', ['-', ['val->i64', nonce], 2], 16]],
                        [ap, i64, ['+', ['-', ['val->i64', aad], 2], 16]],
                        [pp, i64, ['+', ['-', ['val->i64', src], 2], 16]],
                        [op, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                        [otk, ptr, [alloca, 64]]
                    ],
                    [
                        'if',
                        ['!=', ['and', [call, "rt_w1d_aead_hw_flags"], 68], 0],
                        [
                            'let',
                            [[ctx, ptr, [alloca, 88]]],
                            ['call-void', "rt_w1d_cc_ctx_init", ctx, kp, np, ap, alen],
                            ['if', ['==', [call, "rt_w1d_cc_aead_hw", ctx, pp, plen, op, 0], 1], [ret, out], [ret, [nil]]]
                        ]
                    ],
                    ['call-void', "rt_w1d_chacha20_block_sw", kp, np, 0, otk],
                    ['if', ['>', plen, 0], ['call-void', "rt_w1d_chacha20_xor_sw", kp, np, 1, pp, plen, op]],
                    ['call-void', "rt_w1d_poly1305_aead", otk, ap, alen, op, plen, ['+', op, plen]],
                    ['call-void', "rt_w1d_aead_zero_buf", otk, 64],
                    [ret, out]
                ]
            ]
    end,
    xa_append_fast(
        Hdr,
        [
            [
                'let',
                [
                    [wk, i64, ['val->i64', key]],
                    [wn, i64, ['val->i64', nonce]],
                    [wa, i64, ['val->i64', aad]],
                    [wp, i64, ['val->i64', src]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['and', wk, 7], 2],
                        ['or', ['!=', ['and', wn, 7], 2], ['or', ['!=', ['and', wa, 7], 2], ['!=', ['and', wp, 7], 2]]]
                    ],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wk, 2]], 8], 32],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_key"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', wn, 2]], 8], 12],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_aead_bad_nonce"]], [ret, [nil]]]
                ],
                Body
            ]
        ]
    ).

%% ChaCha20-Poly1305 hardware-leaf adapter and seal/open builtin entrypoints.
% local
xa_air_rt_w1d_aead_cc_builtins() ->
    xa_append_fast(
        [
            [
                routine,
                "rt_w1d_cc_aead_hw",
                [[ctx, ptr], ['$x7', inp, ilen, outp, isdec]],
                '->',
                [i64],
                [attrs, noguard, 'no-tc'],
                [
                    '$x3',
                    ctx,
                    32,
                    inp,
                    40,
                    ilen,
                    48,
                    outp,
                    56,
                    ['$x13', isdec, ['+', outp, ilen], ['+', inp, ilen]],
                    64,
                    isdec,
                    72,
                    0
                ],
                [
                    '$x9',
                    [fl, [call, "rt_w1d_aead_hw_flags"], rc, -1],
                    [store, i64, ctx, 80, fl],
                    [
                        '$x15',
                        ['and', ['!=', ['and', fl, 16], 0], ['>', ilen, 512]],
                        rc,
                        [call, "rt_aead_chacha20_avx512", ['ptr->i64', ctx]]
                    ],
                    ['$x15', ['<', rc, 0], rc, [call, "rt_aead_chacha20_avx2", ['ptr->i64', ctx]]],
                    [ret, rc]
                ]
            ],
            [
                routine,
                "rt_w1d_cc_ctx_init",
                [[ctx, ptr], ['$x7', kp, np, ap, alen]],
                '->',
                nil,
                [attrs, noguard, 'no-tc'],
                ['$x3', ctx, 0, kp, 8, np, 16, ap, 24, alen]
            ]
        ],
        [
            xa_air_rt_w1d_aead_cc_one(
                [
                    routine,
                    "rt_b_bytes_chacha20_poly1305_seal",
                    [[key, val], [nonce, val], [aad, val], [src, val]],
                    '->',
                    [val]
                ],
                nil
            ),
            xa_air_rt_w1d_aead_cc_one(
                [
                    routine,
                    "rt_b_bytes_chacha20_poly1305_open",
                    [[key, val], [nonce, val], [aad, val], [src, val]],
                    '->',
                    [val]
                ],
                true
            )
        ]
    ).

%% FIPS 202 iota round constants RC[0..23] as (low32 high32) halves, so Stage-0 never builds a 64-bit literal.
xa_air_rt_w1d_kk_rc_halves() ->
    [
        [1, 0],
        [32898, 0],
        [32906, 2147483648],
        [2147516416, 2147483648],
        [32907, 0],
        [2147483649, 0],
        [2147516545, 2147483648],
        [32777, 2147483648],
        [138, 0],
        [136, 0],
        [2147516425, 0],
        [2147483658, 0],
        [2147516555, 0],
        [139, 2147483648],
        [32905, 2147483648],
        [32771, 2147483648],
        [32770, 2147483648],
        [128, 2147483648],
        [32778, 0],
        [2147483658, 2147483648],
        [2147516545, 2147483648],
        [32896, 2147483648],
        [2147483649, 0],
        [2147516424, 2147483648]
    ].

%% Flatten (low high) round-constant halves into the little-endian byte list of the `rt_d_keccak_rc` table.
xa_air_rt_w1d_kk_rc_bytes(Hs, Acc) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rt_w1d_kk_rc_bytes(
                al_cdr(Hs),
                xa_macho_push_u32(al_nth(1, al_car(Hs)), xa_macho_push_u32(al_car(al_car(Hs)), Acc))
            )
    end.

%% Keccak rho rotation offsets for lane i = x + 5y.
xa_air_rt_w1d_kk_rho() ->
    [0, 1, 62, 28, 27, 36, 44, 6, 55, 20, 3, 10, 43, 25, 39, 41, 45, 15, 21, 8, 18, 2, 61, 56, 14].

%% Local variable symbol `<p><i>` of the generated permutation.
xa_air_rt_w1d_kk_v(P, I) ->
    al_sym((P ++ al_str(I))).

%% 64-bit left rotation of variable v by n (0..63) in the shl/shr/or idiom the backends fuse into one rotate.
xa_air_rt_w1d_kk_rotl(V, N) ->
    case (N == 0) of
        true -> V;
        false -> ['or', [shl, V, N], [shr, V, (64 - N)]]
    end.

%% Lane loads `(kaI i64 (load i64 st 8I))` for I in i..24, appended to the reversed list acc.
xa_air_rt_w1d_kk_loads(I, Acc) ->
    case (I >= 25) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rt_w1d_kk_loads(
                (I + 1),
                al_cons([xa_air_rt_w1d_kk_v("ka", I), i64, [load, i64, st, (8 * I)]], Acc)
            )
    end.

%% Lane stores `(store i64 st 8I kaI)` for I in i..24.
xa_air_rt_w1d_kk_stores(I, Acc) ->
    case (I >= 25) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rt_w1d_kk_stores(
                (I + 1),
                al_cons([store, i64, st, (8 * I), xa_air_rt_w1d_kk_v("ka", I)], Acc)
            )
    end.

%% Theta bindings: column parities kcX, then kdX = kc(X-1) ^ rotl(kc(X+1), 1), for X in x..4.
xa_air_rt_w1d_kk_theta(X, Cs, Ds) ->
    case (X >= 5) of
        true -> xa_append_fast(lists:reverse(Cs), lists:reverse(Ds));
        false ->
            Col = [
                'xor',
                xa_air_rt_w1d_kk_v("ka", X),
                xa_air_rt_w1d_kk_v("ka", (X + 5)),
                xa_air_rt_w1d_kk_v("ka", (X + 10)),
                xa_air_rt_w1d_kk_v("ka", (X + 15)),
                xa_air_rt_w1d_kk_v("ka", (X + 20))
            ],
            Dx = [
                'xor',
                xa_air_rt_w1d_kk_v("kc", al_mod((X + 4), 5)),
                xa_air_rt_w1d_kk_rotl(xa_air_rt_w1d_kk_v("kc", al_mod((X + 1), 5)), 1)
            ],
            xa_air_rt_w1d_kk_theta(
                (X + 1),
                al_cons([xa_air_rt_w1d_kk_v("kc", X), i64, Col], Cs),
                al_cons([xa_air_rt_w1d_kk_v("kd", X), i64, Dx], Ds)
            )
    end.

%% Theta-apply plus rho and pi bindings: keI = kaI ^ kdX, then kbJ = rotl(keI, rho[I]) at J = y + 5((2x + 3y) mod 5).
xa_air_rt_w1d_kk_rhopi(I, Rho, Acc) ->
    case (I >= 25) of
        true -> lists:reverse(Acc);
        false ->
            X = al_mod(I, 5),
            Y = al_wrap(al_div((I - X), 5)),
            Dst = (Y + (5 * al_mod(((2 * X) + (3 * Y)), 5))),
            E = xa_air_rt_w1d_kk_v("ke", I),
            Be = [xa_air_rt_w1d_kk_v("kb", Dst), i64, xa_air_rt_w1d_kk_rotl(E, al_car(Rho))],
            xa_air_rt_w1d_kk_rhopi(
                (I + 1),
                al_cdr(Rho),
                [Be | al_cons([E, i64, ['xor', xa_air_rt_w1d_kk_v("ka", I), xa_air_rt_w1d_kk_v("kd", X)]], Acc)]
            )
    end.

%% Chi updates `(set! kaI (xor kbI (and (xor kb(I+1) -1) kb(I+2))))` within each row of 5 lanes.
xa_air_rt_w1d_kk_chi(I, Acc) ->
    case (I >= 25) of
        true -> lists:reverse(Acc);
        false ->
            X = al_mod(I, 5),
            Row = (I - X),
            B1 = xa_air_rt_w1d_kk_v("kb", (Row + al_mod((X + 1), 5))),
            B2 = xa_air_rt_w1d_kk_v("kb", (Row + al_mod((X + 2), 5))),
            xa_air_rt_w1d_kk_chi(
                (I + 1),
                al_cons([
                    'set!',
                    xa_air_rt_w1d_kk_v("ka", I),
                    ['xor', xa_air_rt_w1d_kk_v("kb", I), ['and', ['xor', B1, -1], B2]]
                ], Acc)
            )
    end.

%% Constant-time portable `rt_w1d_keccak_f1600_sw(stp)`: 24 Keccak-f[1600] rounds in place over the 25
%% little-endian lanes at address stp, one generated round per loop iteration with iota read from `rt_d_keccak_rc`.
xa_air_rt_w1d_keccak_f1600_routine() ->
    [
        routine,
        "rt_w1d_keccak_f1600_sw",
        [[stp, i64]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [[st, ptr, ['i64->ptr', stp]]],
            [
                'let',
                xa_append_fast(
                    xa_air_rt_w1d_kk_loads(0, nil),
                    [[rcp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_keccak_rc"]]]], [r, i64, 0]]
                ),
                [
                    while,
                    ['<', r, 24],
                    ['let*' | al_cons(xa_append_fast(
                        xa_air_rt_w1d_kk_theta(0, nil, nil),
                        xa_air_rt_w1d_kk_rhopi(0, xa_air_rt_w1d_kk_rho(), nil)
                    ), xa_append_fast(
                        xa_air_rt_w1d_kk_chi(0, nil),
                        [
                            ['set!', ka0, ['xor', ka0, [load, i64, rcp, 0]]],
                            ['set!', rcp, ['ptr+', rcp, 8]],
                            ['set!', r, ['+', r, 1]]
                        ]
                    ))]
                ],
                al_cons(progn, xa_air_rt_w1d_kk_stores(0, nil))
            ]
        ]
    ].

%% Keccak sponge helpers: permutation dispatch, absorb with FIPS 202 pad10*1 plus domain byte, and squeeze.
% local
xa_air_rt_w1d_keccak_sponge_sw() ->
    [
        [
            routine,
            "rt_w1d_keccak_p",
            [[stp, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['$x13', [call, "rt_w1d_keccak_p_hw", stp], ['call-void', "rt_w1d_keccak_f1600_sw", stp]]
        ],
        [
            routine,
            "rt_w1d_keccak_absorb",
            [['$x7', stp, mp, n, rate, ds]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[st, ptr, ['i64->ptr', stp]], ['$x2', i, 0, pos, 0]],
                [while, ['<', i, 200], [store, i64, st, i, 0], ['set!', i, ['+', i, 8]]],
                ['set!', pos, [call, "rt_w1d_keccak_absorb_hw", stp, mp, n, rate]],
                [
                    while,
                    ['<=', ['+', pos, rate], n],
                    [
                        'let',
                        [[j, i64, 0]],
                        [
                            while,
                            ['<', j, rate],
                            [store, i64, st, j, ['xor', [load, i64, st, j], ['$x6', ['+', mp, ['+', pos, j]], 0]]],
                            ['set!', j, ['+', j, 8]]
                        ]
                    ],
                    ['call-void', "rt_w1d_keccak_p", stp],
                    ['$x23', pos, rate]
                ],
                [
                    '$x9',
                    ['rem', ['-', n, pos], k, 0],
                    [
                        while,
                        ['<', k, 'rem'],
                        ['$x4', st, k, ['xor', ['$x5', st, k], ['$x5', ['i64->ptr', ['+', mp, ['+', pos, k]]], 0]]],
                        ['set!', k, ['+', k, 1]]
                    ],
                    ['$x4', st, 'rem', ['xor', ['$x5', st, 'rem'], ds]],
                    [
                        'if',
                        ['and', ['==', 'rem', ['-', rate, 1]], ['!=', ['and', ds, 128], 0]],
                        ['call-void', "rt_w1d_keccak_p", stp]
                    ],
                    ['$x4', st, ['-', rate, 1], ['xor', ['$x5', st, ['-', rate, 1]], 128]]
                ],
                ['call-void', "rt_w1d_keccak_p", stp]
            ]
        ],
        [
            routine,
            "rt_w1d_keccak_squeeze",
            [['$x7', stp, op, outlen, rate]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[pos, i64, 0]],
                [
                    while,
                    ['<', pos, outlen],
                    [
                        '$x9',
                        [k, ['if', ['>', ['-', outlen, pos], rate], rate, ['-', outlen, pos]]],
                        [memcpy, ['i64->ptr', ['+', op, pos]], ['i64->ptr', stp], k],
                        ['$x23', pos, k],
                        ['if', ['<', pos, outlen], ['call-void', "rt_w1d_keccak_p", stp]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_keccak_params_ok",
            [['$x7', r, d]],
            i64,
            ['if', ['or', ['u>', ['-', r, 8], 184], ['!=', ['and', r, 7], 0]], [ret, 0]],
            ['if', ['u>', ['-', d, 1], 254], [ret, 0]],
            [ret, 1]
        ]
    ].

%% Keccak builtin entrypoints: `bytes-keccak-f1600`, `bytes-keccak-absorb` and `bytes-keccak-sponge`.
% local
xa_air_rt_w1d_keccak_builtins() ->
    [
        [
            routine,
            "rt_b_bytes_keccak_f1600",
            [[s, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    '$x11',
                    ['!=', [load, i64, ['i64->ptr', ['-', ws, 2]], 8], 200],
                    ['call-void', "rt_fatal_str", [data, "rt_d_keccak_bad"]],
                    [ret, [nil]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 4]],
                [
                    'let*',
                    [[out, val, [call, "rt_str_alloc", 200]], [op, i64, ['+', ['-', ['val->i64', out], 2], 16]]],
                    [memcpy, ['i64->ptr', op], ['i64->ptr', ['+', ['-', ['val->i64', s], 2], 16]], 200],
                    ['call-void', "rt_w1d_keccak_p", op],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_keccak_absorb",
            [[msg, val], [rate, val], [ds, val]],
            '->',
            [val],
            [
                '$x9',
                [wm, ['val->i64', msg], wr, ['val->i64', rate], wd, ['val->i64', ds]],
                ['if', ['!=', ['and', wm, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['$x12', ['or', ['and', wr, 7], ['and', wd, 7]], [tailcall, "rt_w1d_err_not_num_val"]],
                [
                    '$x9',
                    [r, [sar, wr, 3], d, [sar, wd, 3], n, [load, i64, ['i64->ptr', ['-', wm, 2]], 8]],
                    [
                        '$x13',
                        [call, "rt_w1d_keccak_params_ok", r, d],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_keccak_bad"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['*', 4, ['+', [udiv, n, r], 2]]]
                    ],
                    [
                        'let*',
                        [[out, val, [call, "rt_str_alloc", 200]], [op, i64, ['+', ['-', ['val->i64', out], 2], 16]]],
                        ['call-void', "rt_w1d_keccak_absorb", op, ['+', ['-', ['val->i64', msg], 2], 16], n, r, d],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_keccak_sponge",
            [[msg, val], [rate, val], [ds, val], [outlen, val]],
            '->',
            [val],
            [
                '$x9',
                [wm, ['val->i64', msg], wr, ['val->i64', rate], wd, ['val->i64', ds], wo, ['val->i64', outlen]],
                ['if', ['!=', ['and', wm, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    '$x12',
                    ['or', ['and', wr, 7], ['or', ['and', wd, 7], ['and', wo, 7]]],
                    [tailcall, "rt_w1d_err_not_num_val"]
                ],
                [
                    '$x9',
                    [r, [sar, wr, 3], d, [sar, wd, 3], o, [sar, wo, 3], n, [load, i64, ['i64->ptr', ['-', wm, 2]], 8]],
                    [
                        '$x11',
                        ['or', ['==', [call, "rt_w1d_keccak_params_ok", r, d], 0], ['u>', o, 4294967296]],
                        ['call-void', "rt_fatal_str", [data, "rt_d_keccak_bad"]],
                        [ret, [nil]]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['*', 4, ['$x40', [udiv, n, r], 2, [udiv, o, r]]]]
                    ],
                    [
                        'let*',
                        [[out, val, [call, "rt_str_alloc", o]], [st, ptr, [alloca, 200]]],
                        [
                            'call-void',
                            "rt_w1d_keccak_absorb",
                            ['ptr->i64', st],
                            ['+', ['-', ['val->i64', msg], 2], 16],
                            n,
                            r,
                            d
                        ],
                        [
                            'call-void',
                            "rt_w1d_keccak_squeeze",
                            ['ptr->i64', st],
                            ['+', ['-', ['val->i64', out], 2], 16],
                            o,
                            r
                        ],
                        [memset, st, [trunc, i8, 0], 200],
                        [ret, out]
                    ]
                ]
            ]
        ]
    ].

%% 4-way Keccak core over four interleaved 200-byte states (lane i of state j at byte 32 i + 8 j): the lazily probed
%% AVX2 leaf `rt_keccak4x_hw` (x86-64, unless ALIEN_NO_HW_PQC=1), else four portable scalar permutations.
% local
xa_air_rt_w1d_keccak4_sw() ->
    [
        [
            routine,
            "rt_w1d_pqc_hw_flags",
            nil,
            i64,
            [
                'let*',
                [[p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_pqc_hw_flags"]]]], [f, i64, [load, i64, p, 0]]],
                ['if', ['!=', f, 0], [ret, f]],
                ['$x9', [v, [call, "rt_pqc_hw_probe", 0]], [store, i64, p, 0, v], [ret, v]]
            ]
        ],
        [
            routine,
            "rt_w1d_keccak_p4",
            [[stp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tmp, ptr, [alloca, 200]], [st, ptr, ['i64->ptr', stp]], ['$x2', done, 0, j, 0]],
                [
                    '$x12',
                    ['and', [call, "rt_w1d_pqc_hw_flags"], 2],
                    ['set!', done, [call, "rt_keccak4x_hw", stp, ['val->i64', [data, "rt_d_keccak_rc"]]]]
                ],
                [
                    '$x11',
                    ['==', done, 0],
                    [
                        while,
                        ['<', j, 4],
                        [
                            '$x9',
                            [i, 0, k, 0],
                            [
                                while,
                                ['<', i, 25],
                                [store, i64, tmp, [shl, i, 3], [load, i64, st, ['+', [shl, i, 5], [shl, j, 3]]]],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['call-void', "rt_w1d_keccak_f1600_sw", ['ptr->i64', tmp]],
                            [
                                while,
                                ['<', k, 25],
                                [store, i64, st, ['+', [shl, k, 5], [shl, j, 3]], [load, i64, tmp, [shl, k, 3]]],
                                ['set!', k, ['+', k, 1]]
                            ]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ],
                    [memset, tmp, [trunc, i8, 0], 200]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_keccak_absorb4",
            [['$x7', stp, mp, n, rate, ds]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[st, ptr, ['i64->ptr', stp]], ['$x2', i, 0, pos, 0, 'rem', 0, j, 0]],
                [while, ['<', i, 800], [store, i64, st, i, 0], ['set!', i, ['+', i, 8]]],
                [
                    while,
                    ['<=', ['+', pos, rate], n],
                    [
                        '$x9',
                        [jb, 0],
                        [
                            while,
                            ['<', jb, 4],
                            [
                                '$x9',
                                [w, 0, src, ['+', mp, ['$x22', jb, n, pos]]],
                                [
                                    while,
                                    ['<', w, rate],
                                    [
                                        '$x9',
                                        [o, ['+', [shl, w, 2], [shl, jb, 3]]],
                                        [store, i64, st, o, ['xor', [load, i64, st, o], ['$x6', ['+', src, w], 0]]]
                                    ],
                                    ['$x23', w, 8]
                                ]
                            ],
                            ['$x23', jb, 1]
                        ]
                    ],
                    ['call-void', "rt_w1d_keccak_p4", stp],
                    ['$x23', pos, rate]
                ],
                ['set!', 'rem', ['-', n, pos]],
                [
                    while,
                    ['<', j, 4],
                    [
                        '$x9',
                        [
                            k,
                            0,
                            src,
                            ['+', mp, ['$x22', j, n, pos]],
                            o1,
                            ['$x40', [shl, [shr, 'rem', 3], 5], [shl, j, 3], ['and', 'rem', 7]]
                        ],
                        [
                            while,
                            ['<', k, 'rem'],
                            [
                                '$x9',
                                [o, ['$x40', [shl, [shr, k, 3], 5], [shl, j, 3], ['and', k, 7]]],
                                ['$x4', st, o, ['xor', ['$x5', st, o], ['$x5', ['i64->ptr', ['+', src, k]], 0]]]
                            ],
                            ['set!', k, ['+', k, 1]]
                        ],
                        ['$x4', st, o1, ['xor', ['$x5', st, o1], ds]]
                    ],
                    ['set!', j, ['+', j, 1]]
                ],
                [
                    'if',
                    ['and', ['==', 'rem', ['-', rate, 1]], ['!=', ['and', ds, 128], 0]],
                    ['call-void', "rt_w1d_keccak_p4", stp]
                ],
                ['set!', j, 0],
                [
                    while,
                    ['<', j, 4],
                    [
                        '$x9',
                        [o2, ['$x40', [shl, [shr, ['-', rate, 1], 3], 5], [shl, j, 3], 7]],
                        ['$x4', st, o2, ['xor', ['$x5', st, o2], 128]]
                    ],
                    ['set!', j, ['+', j, 1]]
                ],
                ['call-void', "rt_w1d_keccak_p4", stp]
            ]
        ],
        [
            routine,
            "rt_w1d_keccak_squeeze4",
            [['$x7', stp, op, outlen, rate]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[st, ptr, ['i64->ptr', stp]], [pos, i64, 0]],
                [
                    while,
                    ['<', pos, outlen],
                    [
                        '$x9',
                        [k, ['if', ['>', ['-', outlen, pos], rate], rate, ['-', outlen, pos]], j, 0],
                        [
                            while,
                            ['<', j, 4],
                            [
                                '$x9',
                                [dp, ['+', op, ['$x22', j, outlen, pos]], b, 0],
                                [
                                    while,
                                    ['<=', ['+', b, 8], k],
                                    [store, i64, ['i64->ptr', ['+', dp, b]], 0, [load, i64, st, ['+', [shl, b, 2], [shl, j, 3]]]],
                                    ['$x23', b, 8]
                                ],
                                [
                                    while,
                                    ['<', b, k],
                                    [
                                        store,
                                        i8,
                                        ['i64->ptr', ['+', dp, b]],
                                        0,
                                        [load, i8, st, ['$x40', [shl, [shr, b, 3], 5], [shl, j, 3], ['and', b, 7]]]
                                    ],
                                    ['set!', b, ['+', b, 1]]
                                ]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ],
                        ['$x23', pos, k],
                        ['if', ['<', pos, outlen], ['call-void', "rt_w1d_keccak_p4", stp]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_keccak_il4",
            [['$x7', il, src, dir]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[ip, ptr, ['i64->ptr', il]], [sp, ptr, ['i64->ptr', src]], [j, i64, 0]],
                [
                    while,
                    ['<', j, 4],
                    [
                        'let',
                        [[l, i64, 0]],
                        [
                            while,
                            ['<', l, 25],
                            [
                                '$x13',
                                dir,
                                [store, i64, ip, ['+', [shl, l, 5], [shl, j, 3]], [load, i64, sp, ['$x22', j, 200, [shl, l, 3]]]],
                                [store, i64, sp, ['$x22', j, 200, [shl, l, 3]], [load, i64, ip, ['+', [shl, l, 5], [shl, j, 3]]]]
                            ],
                            ['set!', l, ['+', l, 1]]
                        ]
                    ],
                    ['set!', j, ['+', j, 1]]
                ]
            ]
        ]
    ].

%% 4-way Keccak builtin entrypoints: `bytes-keccak-f1600-4x` and `bytes-keccak-xof4x`.
% local
xa_air_rt_w1d_keccak4_builtins() ->
    [
        [
            routine,
            "rt_b_bytes_keccak_f1600_4x",
            [[s, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['!=', [load, i64, ['i64->ptr', ['-', ws, 2]], 8], 800],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_keccak_bad"]], [ret, [nil]]]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 16]],
                [
                    'let*',
                    [[out, val, [call, "rt_str_alloc", 800]], [st, ptr, [alloca, 800]]],
                    ['call-void', "rt_w1d_keccak_il4", ['ptr->i64', st], ['+', ['-', ['val->i64', s], 2], 16], 0],
                    ['call-void', "rt_w1d_keccak_p4", ['ptr->i64', st]],
                    ['call-void', "rt_w1d_keccak_il4", ['ptr->i64', st], ['+', ['-', ['val->i64', out], 2], 16], 1],
                    [memset, st, [trunc, i8, 0], 800],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_bytes_keccak_xof4x",
            [[msg, val], [rate, val], [ds, val], [outlen, val]],
            '->',
            [val],
            [
                '$x9',
                [wm, ['val->i64', msg], wr, ['val->i64', rate], wd, ['val->i64', ds], wo, ['val->i64', outlen]],
                ['if', ['!=', ['and', wm, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    '$x12',
                    ['or', ['and', wr, 7], ['or', ['and', wd, 7], ['and', wo, 7]]],
                    [tailcall, "rt_w1d_err_not_num_val"]
                ],
                [
                    '$x9',
                    [r, [sar, wr, 3], d, [sar, wd, 3], o, [sar, wo, 3], n4, [load, i64, ['i64->ptr', ['-', wm, 2]], 8]],
                    [
                        'if',
                        [
                            'or',
                            ['==', [call, "rt_w1d_keccak_params_ok", r, d], 0],
                            ['or', ['u>', o, 1073741824], ['!=', ['and', n4, 3], 0]]
                        ],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_keccak_bad"]], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        ['call-void', "rt_w1d_sb_charge", ['*', 16, ['$x40', [udiv, [shr, n4, 2], r], 2, [udiv, o, r]]]]
                    ],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", ['+', [shl, o, 2], 800]]],
                            [st, ptr, [alloca, 800]],
                            [op, i64, ['+', ['-', ['val->i64', out], 2], 16]]
                        ],
                        [
                            'call-void',
                            "rt_w1d_keccak_absorb4",
                            ['ptr->i64', st],
                            ['+', ['-', ['val->i64', msg], 2], 16],
                            [shr, n4, 2],
                            r,
                            d
                        ],
                        ['call-void', "rt_w1d_keccak_squeeze4", ['ptr->i64', st], op, o, r],
                        ['call-void', "rt_w1d_keccak_il4", ['ptr->i64', st], ['+', op, [shl, o, 2]], 1],
                        [memset, st, [trunc, i8, 0], 800],
                        [ret, out]
                    ]
                ]
            ]
        ]
    ].

%% Raw compact Keccak routine list.
% local
xa_air_rt_w1d_keccak_raw() ->
    al_cons(xa_air_rt_w1d_keccak_f1600_routine(), xa_append_fast(
    xa_air_rt_w1d_keccak_sponge_sw(),
    xa_append_fast(
        xa_air_rt_w1d_keccak_builtins(),
        xa_append_fast(xa_air_rt_w1d_keccak4_sw(), xa_air_rt_w1d_keccak4_builtins())
    )
)).

%% Complete Keccak routine list merged into `xa-air-rt-w1d-aead-routines` (eagerly expanded).
xa_air_rt_w1d_keccak_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w1d_keccak_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% FIPS 204 centered Montgomery twiddles 1753^BitRev8(i) * 2^32 mod q (index 0 unused), as in crypto_mldsa_ntt.
xa_air_rt_w1d_pq_mldsa_zetas() ->
    [
        -4186625,
        25847,
        -2608894,
        -518909,
        237124,
        -777960,
        -876248,
        466468,
        1826347,
        2353451,
        -359251,
        -2091905,
        3119733,
        -2884855,
        3111497,
        2680103,
        2725464,
        1024112,
        -1079900,
        3585928,
        -549488,
        -1119584,
        2619752,
        -2108549,
        -2118186,
        -3859737,
        -1399561,
        -3277672,
        1757237,
        -19422,
        4010497,
        280005,
        2706023,
        95776,
        3077325,
        3530437,
        -1661693,
        -3592148,
        -2537516,
        3915439,
        -3861115,
        -3043716,
        3574422,
        -2867647,
        3539968,
        -300467,
        2348700,
        -539299,
        -1699267,
        -1643818,
        3505694,
        -3821735,
        3507263,
        -2140649,
        -1600420,
        3699596,
        811944,
        531354,
        954230,
        3881043,
        3900724,
        -2556880,
        2071892,
        -2797779,
        -3930395,
        -1528703,
        -3677745,
        -3041255,
        -1452451,
        3475950,
        2176455,
        -1585221,
        -1257611,
        1939314,
        -4083598,
        -1000202,
        -3190144,
        -3157330,
        -3632928,
        126922,
        3412210,
        -983419,
        2147896,
        2715295,
        -2967645,
        -3693493,
        -411027,
        -2477047,
        -671102,
        -1228525,
        -22981,
        -1308169,
        -381987,
        1349076,
        1852771,
        -1430430,
        -3343383,
        264944,
        508951,
        3097992,
        44288,
        -1100098,
        904516,
        3958618,
        -3724342,
        -8578,
        1653064,
        -3249728,
        2389356,
        -210977,
        759969,
        -1316856,
        189548,
        -3553272,
        3159746,
        -1851402,
        -2409325,
        -177440,
        1315589,
        1341330,
        1285669,
        -1584928,
        -812732,
        -1439742,
        -3019102,
        -3881060,
        -3628969,
        3839961,
        2091667,
        3407706,
        2316500,
        3817976,
        -3342478,
        2244091,
        -2446433,
        -3562462,
        266997,
        2434439,
        -1235728,
        3513181,
        -3520352,
        -3759364,
        -1197226,
        -3193378,
        900702,
        1859098,
        909542,
        819034,
        495491,
        -1613174,
        -43260,
        -522500,
        -655327,
        -3122442,
        2031748,
        3207046,
        -3556995,
        -525098,
        -768622,
        -3595838,
        342297,
        286988,
        -2437823,
        4108315,
        3437287,
        -3342277,
        1735879,
        203044,
        2842341,
        2691481,
        -2590150,
        1265009,
        4055324,
        1247620,
        2486353,
        1595974,
        -3767016,
        1250494,
        2635921,
        -3548272,
        -2994039,
        1869119,
        1903435,
        -1050970,
        -1333058,
        1237275,
        -3318210,
        -1430225,
        -451100,
        1312455,
        3306115,
        -1962642,
        -1279661,
        1917081,
        -2546312,
        -1374803,
        1500165,
        777191,
        2235880,
        3406031,
        -542412,
        -2831860,
        -1671176,
        -1846953,
        -2584293,
        -3724270,
        594136,
        -3776993,
        -2013608,
        2432395,
        2454455,
        -164721,
        1957272,
        3369112,
        185531,
        -1207385,
        -3183426,
        162844,
        1616392,
        3014001,
        810149,
        1652634,
        -3694233,
        -1799107,
        -3038916,
        3523897,
        3866901,
        269760,
        2213111,
        -975884,
        1717735,
        472078,
        -426683,
        1723600,
        -1803090,
        1910376,
        -1667432,
        -1104333,
        -260646,
        -3833893,
        -2939036,
        -2235985,
        -420899,
        -2286327,
        183443,
        -976891,
        1612842,
        -3545687,
        -554416,
        3919660,
        -48306,
        -1362209,
        3937738,
        1400424,
        -846154,
        1976782
    ].

%% FIPS 203 centered Montgomery twiddles 17^BitRev7(i) * 2^16 mod q, as in crypto_mlkem_ntt.
xa_air_rt_w1d_pq_mlkem_zetas() ->
    [
        -1044,
        -758,
        -359,
        -1517,
        1493,
        1422,
        287,
        202,
        -171,
        622,
        1577,
        182,
        962,
        -1202,
        -1474,
        1468,
        573,
        -1325,
        264,
        383,
        -829,
        1458,
        -1602,
        -130,
        -681,
        1017,
        732,
        608,
        -1542,
        411,
        -205,
        -1571,
        1223,
        652,
        -552,
        1015,
        -1293,
        1491,
        -282,
        -1544,
        516,
        -8,
        -320,
        -666,
        -1618,
        -1162,
        126,
        1469,
        -853,
        -90,
        -271,
        830,
        107,
        -1421,
        -247,
        -951,
        -398,
        961,
        -1508,
        -725,
        448,
        -1065,
        677,
        -1275,
        -1103,
        430,
        555,
        843,
        -1251,
        871,
        1550,
        105,
        422,
        587,
        177,
        -235,
        -291,
        -460,
        1574,
        1653,
        -246,
        778,
        1159,
        -147,
        -777,
        1483,
        -602,
        1119,
        -1590,
        644,
        -872,
        349,
        418,
        329,
        -156,
        -75,
        817,
        1097,
        603,
        610,
        1322,
        -1285,
        -1465,
        384,
        -1215,
        -136,
        1218,
        -1335,
        -874,
        220,
        -1187,
        -1659,
        -1185,
        -1530,
        -1278,
        794,
        -1510,
        -854,
        -870,
        478,
        -108,
        -308,
        996,
        991,
        958,
        -1460,
        1522,
        1628
    ].

%% Little-endian i32 bytes of the signed integers xs, appended to the reversed byte list acc.
xa_air_rt_w1d_pq_i32_bytes(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rt_w1d_pq_i32_bytes(
                al_cdr(Xs),
                xa_macho_push_u32(
                    case (al_car(Xs) < 0) of
                        true -> (al_car(Xs) + 4294967296);
                        false -> al_car(Xs)
                    end,
                    Acc
                )
            )
    end.

%% The four twiddles (z0, z1, z2, z3) of one AVX2 small-step vector, appended reversed to acc.
xa_air_rt_w1d_pq_aux4(Z0, Z1, Z2, Z3, Acc) ->
    [Z3 | [Z2 | [Z1 | al_cons(Z0, Acc)]]].

%% Signed twiddle s * zs[k] of the table zs.
xa_air_rt_w1d_pq_zs(Zs, K, S) ->
    (S * al_nth(K, Zs)).

%% One 32-vector AVX2 small-step twiddle table (reversed onto acc): kind 0 = step 2 forward ([k k k+1 k+1] with
%% k = 64 + 2m), 1 = step 1 forward ([k k+2 k+1 k+3], k = 128 + 4m), 2 = step 1 inverse ([k k-2 k-1 k-3], k = 255 - 4m),
%% 3 = step 2 inverse ([k k k-1 k-1], k = 127 - 2m); s is the sign applied to every twiddle.
xa_air_rt_w1d_pq_aux_tbl(Zs, Kind, S, M, Acc) ->
    case (M >= 32) of
        true -> Acc;
        false ->
            xa_air_rt_w1d_pq_aux_tbl(
                Zs,
                Kind,
                S,
                (M + 1),
                case (Kind == 0) of
                    true -> K = (64 + (2 * M)),
                    xa_air_rt_w1d_pq_aux4(
                        xa_air_rt_w1d_pq_zs(Zs, K, S),
                        xa_air_rt_w1d_pq_zs(Zs, K, S),
                        xa_air_rt_w1d_pq_zs(Zs, (K + 1), S),
                        xa_air_rt_w1d_pq_zs(Zs, (K + 1), S),
                        Acc
                    );
                    false -> case (Kind == 1) of
                        true -> K_1 = (128 + (4 * M)),
                        xa_air_rt_w1d_pq_aux4(
                            xa_air_rt_w1d_pq_zs(Zs, K_1, S),
                            xa_air_rt_w1d_pq_zs(Zs, (K_1 + 2), S),
                            xa_air_rt_w1d_pq_zs(Zs, (K_1 + 1), S),
                            xa_air_rt_w1d_pq_zs(Zs, (K_1 + 3), S),
                            Acc
                        );
                        false -> case (Kind == 2) of
                            true -> K_2 = (255 - (4 * M)),
                            xa_air_rt_w1d_pq_aux4(
                                xa_air_rt_w1d_pq_zs(Zs, K_2, S),
                                xa_air_rt_w1d_pq_zs(Zs, (K_2 - 2), S),
                                xa_air_rt_w1d_pq_zs(Zs, (K_2 - 1), S),
                                xa_air_rt_w1d_pq_zs(Zs, (K_2 - 3), S),
                                Acc
                            );
                            false -> K_3 = (127 - (2 * M)),
                            xa_air_rt_w1d_pq_aux4(
                                xa_air_rt_w1d_pq_zs(Zs, K_3, S),
                                xa_air_rt_w1d_pq_zs(Zs, K_3, S),
                                xa_air_rt_w1d_pq_zs(Zs, (K_3 - 1), S),
                                xa_air_rt_w1d_pq_zs(Zs, (K_3 - 1), S),
                                Acc
                            )
                        end
                    end
                end
            )
    end.

%% The six 512-byte AVX2 small-step twiddle tables of `rt_ntt_avx2`, as i32 values in order: ML-DSA forward step 2
%% and step 1, ML-DSA inverse step 1 and step 2 (negated twiddles), ML-KEM forward step 2 and inverse step 2.
xa_air_rt_w1d_pq_aux_vals() ->
    D = xa_air_rt_w1d_pq_mldsa_zetas(),
    K = xa_air_rt_w1d_pq_mlkem_zetas(),
    _Th1 = nil,
    _Th2 = xa_air_rt_w1d_pq_aux_tbl(D, 0, 1, 0, _Th1),
    _Th3 = xa_air_rt_w1d_pq_aux_tbl(D, 1, 1, 0, _Th2),
    _Th4 = xa_air_rt_w1d_pq_aux_tbl(D, 2, -1, 0, _Th3),
    _Th5 = xa_air_rt_w1d_pq_aux_tbl(D, 3, -1, 0, _Th4),
    _Th6 = xa_air_rt_w1d_pq_aux_tbl(K, 0, 1, 0, _Th5),
    _Th7 = xa_air_rt_w1d_pq_aux_tbl(K, 3, 1, 0, _Th6),
    lists:reverse(_Th7).

%% The AVX2 ML-KEM BaseCaseMultiply twiddles (reversed onto acc): for each 4-coefficient vector v (pairs 2v, 2v + 1)
%% the lanes [z 0 -z 0] with z = zetas[64 + v].
xa_air_rt_w1d_pq_mul_zetas(Zs, V, Acc) ->
    case (V >= 64) of
        true -> Acc;
        false ->
            xa_air_rt_w1d_pq_mul_zetas(
                Zs,
                (V + 1),
                xa_air_rt_w1d_pq_aux4(al_nth((64 + V), Zs), 0, (0 - al_nth((64 + V), Zs)), 0, Acc)
            )
    end.

%% NTT data: both twiddle tables and the AVX2 small-step tables as little-endian i32 slots, and the error string.
xa_air_rt_w1d_pq_data() ->
    [
        [data, "rt_d_mldsa_zeta", "raw", xa_air_rt_w1d_pq_i32_bytes(xa_air_rt_w1d_pq_mldsa_zetas(), nil)],
        [data, "rt_d_mlkem_zeta", "raw", xa_air_rt_w1d_pq_i32_bytes(xa_air_rt_w1d_pq_mlkem_zetas(), nil)],
        [data, "rt_d_pq_ntt_aux", "raw", xa_air_rt_w1d_pq_i32_bytes(xa_air_rt_w1d_pq_aux_vals(), nil)],
        [
            data,
            "rt_d_pq_mul_zeta",
            "raw",
            xa_air_rt_w1d_pq_i32_bytes(
                lists:reverse(xa_air_rt_w1d_pq_mul_zetas(xa_air_rt_w1d_pq_mlkem_zetas(), 0, nil)),
                nil
            )
        ],
        [data, "rt_d_pq_ntt_bad", "string", "i64-vec-ntt: invalid mode, offset or polynomial count\n"],
        [data, "rt_d_pq_mul_bad", "string", "i64-vec-pqmul: invalid spec or polynomial index\n"]
    ].

%% Portable constant-time transforms over one 256-coefficient polynomial of raw i64 lanes at vp. Every loop bound,
%% index and twiddle depends only on public layer counters; the arithmetic is the exact sequence of the matching
%% crypto_mldsa_ntt / crypto_mlkem_ntt functions, so the results are bit-identical.
% local
xa_air_rt_w1d_pq_ntt_sw() ->
    [
        [
            routine,
            "rt_w1d_mldsa_ntt",
            [[vp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [p, ptr, ['i64->ptr', vp]],
                    [zt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_mldsa_zeta"]]]],
                    ['$x2', k, 1, step, 128]
                ],
                [
                    while,
                    ['>', step, 0],
                    [
                        '$x9',
                        [start, 0],
                        [
                            while,
                            ['<', start, 256],
                            [
                                '$x9',
                                [z, [sext, i64, [load, i32, zt, [shl, k, 2]]], j, start],
                                ['set!', k, ['+', k, 1]],
                                [
                                    while,
                                    ['<', j, ['+', start, step]],
                                    [
                                        '$x8',
                                        [
                                            a,
                                            [load, i64, p, [shl, j, 3]],
                                            x,
                                            ['*', z, [load, i64, p, [shl, ['+', j, step], 3]]],
                                            t0,
                                            [sext, i64, [trunc, i32, ['*', [sext, i64, [trunc, i32, x]], 58728449]]],
                                            b,
                                            [sar, ['$x18', x, t0, 8380417], 32],
                                            s,
                                            ['+', a, b],
                                            d,
                                            ['-', a, b]
                                        ],
                                        [
                                            '$x3',
                                            p,
                                            [shl, j, 3],
                                            ['$x18', s, [sar, ['+', s, 4194304], 23], 8380417],
                                            [shl, ['+', j, step], 3],
                                            ['$x18', d, [sar, ['+', d, 4194304], 23], 8380417]
                                        ]
                                    ],
                                    ['set!', j, ['+', j, 1]]
                                ]
                            ],
                            ['$x23', start, [shl, step, 1]]
                        ]
                    ],
                    ['set!', step, [shr, step, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_mldsa_invntt",
            [[vp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [p, ptr, ['i64->ptr', vp]],
                    [zt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_mldsa_zeta"]]]],
                    ['$x2', k0, 255, step, 1, i, 0]
                ],
                [
                    while,
                    ['<', step, 256],
                    [
                        '$x9',
                        [start, 0, k, k0],
                        [
                            while,
                            ['<', start, 256],
                            [
                                '$x9',
                                [z, ['-', 0, [sext, i64, [load, i32, zt, [shl, k, 2]]]], j, start],
                                ['set!', k, ['-', k, 1]],
                                [
                                    while,
                                    ['<', j, ['+', start, step]],
                                    [
                                        '$x8',
                                        [
                                            a,
                                            [load, i64, p, [shl, j, 3]],
                                            b,
                                            [load, i64, p, [shl, ['+', j, step], 3]],
                                            s,
                                            ['+', a, b],
                                            x,
                                            ['*', z, ['-', a, b]],
                                            t0,
                                            [sext, i64, [trunc, i32, ['*', [sext, i64, [trunc, i32, x]], 58728449]]]
                                        ],
                                        [
                                            '$x3',
                                            p,
                                            [shl, j, 3],
                                            ['$x18', s, [sar, ['+', s, 4194304], 23], 8380417],
                                            [shl, ['+', j, step], 3],
                                            [sar, ['$x18', x, t0, 8380417], 32]
                                        ]
                                    ],
                                    ['set!', j, ['+', j, 1]]
                                ]
                            ],
                            ['$x23', start, [shl, step, 1]]
                        ]
                    ],
                    ['$x10', k0, [shr, k0, 1], step, [shl, step, 1]]
                ],
                [
                    while,
                    ['<', i, 256],
                    [
                        '$x8',
                        [
                            x,
                            ['*', [load, i64, p, [shl, i, 3]], 41978],
                            t0,
                            [sext, i64, [trunc, i32, ['*', [sext, i64, [trunc, i32, x]], 58728449]]]
                        ],
                        [store, i64, p, [shl, i, 3], [sar, ['$x18', x, t0, 8380417], 32]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_mlkem_ntt",
            [[vp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [p, ptr, ['i64->ptr', vp]],
                    [zt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_mlkem_zeta"]]]],
                    ['$x2', k, 1, step, 128, i, 0]
                ],
                [
                    while,
                    ['>', step, 1],
                    [
                        '$x9',
                        [start, 0],
                        [
                            while,
                            ['<', start, 256],
                            [
                                '$x9',
                                [z, [sext, i64, [load, i32, zt, [shl, k, 2]]], j, start],
                                ['set!', k, ['+', k, 1]],
                                [
                                    while,
                                    ['<', j, ['+', start, step]],
                                    [
                                        '$x8',
                                        [
                                            a,
                                            [load, i64, p, [shl, j, 3]],
                                            x,
                                            ['*', z, [load, i64, p, [shl, ['+', j, step], 3]]],
                                            tt,
                                            [sar, ['$x18', x, [sext, i64, [trunc, i16, ['*', x, 62209]]], 3329], 16]
                                        ],
                                        ['$x3', p, [shl, j, 3], ['+', a, tt], [shl, ['+', j, step], 3], ['-', a, tt]]
                                    ],
                                    ['set!', j, ['+', j, 1]]
                                ]
                            ],
                            ['$x23', start, [shl, step, 1]]
                        ]
                    ],
                    ['set!', step, [shr, step, 1]]
                ],
                [
                    while,
                    ['<', i, 256],
                    [
                        '$x9',
                        [x, [load, i64, p, [shl, i, 3]]],
                        [store, i64, p, [shl, i, 3], ['$x18', x, [sar, ['$x22', x, 20159, 33554432], 26], 3329]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_mlkem_invntt",
            [[vp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [p, ptr, ['i64->ptr', vp]],
                    [zt, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_mlkem_zeta"]]]],
                    ['$x2', k0, 127, step, 2, j, 0]
                ],
                [
                    while,
                    ['<', step, 128],
                    [
                        '$x9',
                        [start, 0, k, k0, red, ['if', ['or', ['==', step, 8], ['==', step, 32]], 1, 0]],
                        [
                            while,
                            ['<', start, 256],
                            [
                                '$x9',
                                [z, [sext, i64, [load, i32, zt, [shl, k, 2]]], jj, start],
                                ['set!', k, ['-', k, 1]],
                                [
                                    while,
                                    ['<', jj, ['+', start, step]],
                                    [
                                        '$x8',
                                        [
                                            a,
                                            [load, i64, p, [shl, jj, 3]],
                                            b,
                                            [load, i64, p, [shl, ['+', jj, step], 3]],
                                            s,
                                            ['+', a, b],
                                            x,
                                            ['*', z, ['-', b, a]]
                                        ],
                                        [
                                            '$x3',
                                            p,
                                            [shl, jj, 3],
                                            ['$x13', red, s, ['$x18', s, [sar, ['$x22', s, 20159, 33554432], 26], 3329]],
                                            [shl, ['+', jj, step], 3],
                                            [sar, ['$x18', x, [sext, i64, [trunc, i16, ['*', x, 62209]]], 3329], 16]
                                        ]
                                    ],
                                    ['$x23', jj, 1]
                                ]
                            ],
                            ['$x23', start, [shl, step, 1]]
                        ]
                    ],
                    ['$x10', k0, [shr, k0, 1], step, [shl, step, 1]]
                ],
                [
                    while,
                    ['<', j, 128],
                    [
                        '$x8',
                        [
                            a,
                            [load, i64, p, [shl, j, 3]],
                            b,
                            [load, i64, p, [shl, ['+', j, 128], 3]],
                            x,
                            ['*', 1441, ['+', a, b]],
                            y,
                            ['*', 1397, ['-', b, a]]
                        ],
                        [
                            '$x3',
                            p,
                            [shl, j, 3],
                            [sar, ['$x18', x, [sext, i64, [trunc, i16, ['*', x, 62209]]], 3329], 16],
                            [shl, ['+', j, 128], 3],
                            [sar, ['$x18', y, [sext, i64, [trunc, i16, ['*', y, 62209]]], 3329], 16]
                        ]
                    ],
                    ['set!', j, ['+', j, 1]]
                ]
            ]
        ]
    ].

%% AVX2 NTT dispatch: the leaf's exact 32-bit lane arithmetic matches the scalar routines bit for bit while every input
%% lane x satisfies -2^b <= x < 2^b (b = 30, 29, 15, 13 for modes 0..3; valid FIPS 203 / 204 operands always do). The
%% leaf checks that range itself (OR-accumulated over all lanes, one branch on the aggregate) and returns 0 untouched
%% otherwise; its outputs are sign-extended in-range lanes, so they need no fixnum normalization.
% local
xa_air_rt_w1d_pq_ntt_hw() ->
    [
        [
            routine,
            "rt_w1d_pq_ntt_run",
            [['$x7', vp, mode, n]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [i, 0, hw, ['and', [call, "rt_w1d_pqc_hw_flags"], 2]],
                [
                    while,
                    ['<', i, n],
                    [
                        '$x9',
                        [q, ['+', vp, [shl, i, 11]], done, 0],
                        ['$x15', ['!=', hw, 0], done, [call, "rt_w1d_pq_ntt_hw", q, mode]],
                        [
                            'if',
                            ['==', done, 0],
                            [
                                'let',
                                [[p, ptr, ['i64->ptr', q]], [j, i64, 0]],
                                ['if', ['==', mode, 0], ['call-void', "rt_w1d_mldsa_ntt", q]],
                                ['if', ['==', mode, 1], ['call-void', "rt_w1d_mldsa_invntt", q]],
                                ['if', ['==', mode, 2], ['call-void', "rt_w1d_mlkem_ntt", q]],
                                ['if', ['==', mode, 3], ['call-void', "rt_w1d_mlkem_invntt", q]],
                                [
                                    while,
                                    ['<', j, 256],
                                    [store, i64, p, [shl, j, 3], [sar, [shl, [load, i64, p, [shl, j, 3]], 3], 3]],
                                    ['set!', j, ['+', j, 1]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_pq_ntt_hw",
            [['$x7', q, mode]],
            i64,
            [
                ret,
                [
                    call,
                    "rt_ntt_avx2",
                    q,
                    mode,
                    [
                        'if',
                        ['<', mode, 2],
                        ['val->i64', [data, "rt_d_mldsa_zeta"]],
                        ['val->i64', [data, "rt_d_mlkem_zeta"]]
                    ],
                    ['val->i64', [data, "rt_d_pq_ntt_aux"]]
                ]
            ]
        ]
    ].

%% `i64-vec-ntt` entrypoints: argument checks, the copying `rt_b_` form and the in-place `rt_fbip_` form.
% local
xa_air_rt_w1d_pq_ntt_builtins() ->
    [
        [
            routine,
            "rt_w1d_pq_ntt_chk",
            [[v, val], [mode, val], [o, val], [n, val]],
            '->',
            [i64],
            [
                '$x9',
                [wv, ['val->i64', v], wm, ['val->i64', mode], wo, ['val->i64', o], wn, ['val->i64', n]],
                [
                    '$x11',
                    ['or', ['!=', ['and', wv, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wv], -5], 248], 136]],
                    ['call-void', "rt_err_not_i64v", wv],
                    [ret, 0]
                ],
                ['$x12', ['and', ['or', wm, ['or', wo, wn]], 7], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [
                    '$x9',
                    [m, [sar, wm, 3], off, [sar, wo, 3], cnt, [sar, wn, 3], len, [load, i64, ['i64->ptr', wv], 3]],
                    [
                        '$x11',
                        ['or', ['u>', m, 3], ['or', ['u>', off, len], ['u>', cnt, [shr, ['-', len, off], 8]]]],
                        ['call-void', "rt_fatal_str", [data, "rt_d_pq_ntt_bad"]],
                        [ret, 0]
                    ],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_i64v_inplace",
            [[v, val]],
            i64,
            [
                'let',
                [[wv, i64, ['val->i64', v]]],
                [
                    'if',
                    [
                        'or',
                        ['==', ['tc-load', sandbox], 2],
                        ['!=', ['and', wv, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', wv], -5], 248], 136]
                    ],
                    [ret, 0]
                ],
                [ret, [call, "rt_w1d_vec_writable", ['-', wv, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_i64_vec_ntt",
            [[v, val], [mode, val], [o, val], [n, val]],
            '->',
            [val],
            ['$x13', [call, "rt_w1d_pq_ntt_chk", v, mode, o, n], [ret, [nil]]],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                ['call-void', "rt_w1d_sb_charge", ['+', 1, [shl, [sar, ['val->i64', n], 3], 5]]]
            ],
            [
                '$x8',
                [
                    cnt,
                    [load, i64, ['i64->ptr', ['val->i64', v]], 3],
                    totb,
                    ['+', 16, [shl, cnt, 3]],
                    pc,
                    [call, "rt_alloc", totb]
                ],
                [memcpy, ['i64->ptr', pc], ['i64->ptr', ['-', ['val->i64', v], 5]], totb],
                [
                    store,
                    i64,
                    ['i64->ptr', pc],
                    0,
                    ['and', [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 0], -5]
                ],
                [
                    'call-void',
                    "rt_w1d_pq_ntt_run",
                    ['+', ['+', pc, 16], [shl, [sar, ['val->i64', o], 3], 3]],
                    [sar, ['val->i64', mode], 3],
                    [sar, ['val->i64', n], 3]
                ],
                [ret, ['i64->val', ['or', pc, 5]]]
            ]
        ],
        [
            routine,
            "rt_fbip_i64_vec_ntt",
            [[v, val], [mode, val], [o, val], [n, val]],
            '->',
            [val],
            ['$x13', [call, "rt_w1d_i64v_inplace", v], [tailcall, "rt_b_i64_vec_ntt", v, mode, o, n]],
            ['$x13', [call, "rt_w1d_pq_ntt_chk", v, mode, o, n], [ret, [nil]]],
            [
                'call-void',
                "rt_w1d_pq_ntt_run",
                ['+', ['+', ['val->i64', v], 11], [shl, [sar, ['val->i64', o], 3], 3]],
                [sar, ['val->i64', mode], 3],
                [sar, ['val->i64', n], 3]
            ],
            [ret, v]
        ]
    ].

%% NTT-domain products (`i64-vec-pqmul`): every i64 product and sum is wrapped to 61 bits (sar (shl x 3) 3) before each
%% shift, so the results equal the wrapping fixnum arithmetic of crypto_mldsa_ntt/product-at and the deferred
%% BaseCaseMultiply of crypto_mlkem_ntt/basemul-acc-at bit for bit on every input; loop bounds, offsets and twiddles
%% are public.
% local
xa_air_rt_w1d_pqmul_sw() ->
    [
        [
            routine,
            "rt_w1d_pqmul_dsa",
            [['$x7', dp, ap, bp, acc]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[d, ptr, ['i64->ptr', dp]], [a, ptr, ['i64->ptr', ap]], [b, ptr, ['i64->ptr', bp]], [i, i64, 0]],
                [
                    while,
                    ['<', i, 2048],
                    [
                        '$x8',
                        [
                            p,
                            ['*', [load, i64, a, i], [load, i64, b, i]],
                            s,
                            ['-', ['xor', ['and', p, 4294967295], 2147483648], 2147483648],
                            t0,
                            ['-', ['xor', ['and', ['*', s, 58728449], 4294967295], 2147483648], 2147483648],
                            m,
                            [sar, [sar, [shl, ['$x18', p, t0, 8380417], 3], 3], 32]
                        ],
                        [
                            '$x13',
                            acc,
                            [store, i64, d, i, m],
                            [
                                '$x8',
                                [x, ['+', m, [load, i64, d, i]], q, [sar, [sar, [shl, ['+', x, 4194304], 3], 3], 23]],
                                [store, i64, d, i, [sar, [shl, ['$x18', x, q, 8380417], 3], 3]]
                            ]
                        ]
                    ],
                    ['set!', i, ['+', i, 8]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_pqmul_kem",
            [['$x7', dp, ap, bp, k, asb, zt]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[d, ptr, ['i64->ptr', dp]], [z, ptr, ['i64->ptr', zt]], [p, i64, 0]],
                [
                    while,
                    ['<', p, 128],
                    [
                        '$x8',
                        [
                            zz,
                            [sext, i64, [load, i32, z, [shl, ['+', 64, [shr, p, 1]], 2]]],
                            zv,
                            ['$x13', ['and', p, 1], zz, ['-', 0, zz]],
                            off,
                            [shl, p, 4],
                            s00,
                            0,
                            s11,
                            0,
                            s01,
                            0,
                            j,
                            0
                        ],
                        [
                            while,
                            ['<', j, k],
                            [
                                'let*',
                                [
                                    [aj, ptr, ['i64->ptr', ['+', ap, ['$x22', j, asb, off]]]],
                                    [bj, ptr, ['i64->ptr', ['+', bp, ['+', [shl, j, 11], off]]]],
                                    [
                                        '$x2',
                                        a0,
                                        [load, i64, aj, 0],
                                        a1,
                                        [load, i64, aj, 8],
                                        b0,
                                        [load, i64, bj, 0],
                                        b1,
                                        [load, i64, bj, 8]
                                    ]
                                ],
                                ['$x23', s00, ['*', a0, b0]],
                                ['$x23', s11, ['*', a1, b1]],
                                ['$x23', s01, ['$x22', a0, b1, ['*', a1, b0]]]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ],
                        [
                            '$x8',
                            [
                                x1,
                                [sar, [shl, s01, 3], 3],
                                t1,
                                ['-', ['xor', ['and', ['*', x1, 62209], 65535], 32768], 32768],
                                y,
                                [sar, [shl, s11, 3], 3],
                                ty,
                                ['-', ['xor', ['and', ['*', y, 62209], 65535], 32768], 32768],
                                my,
                                [sar, [sar, [shl, ['$x18', y, ty, 3329], 3], 3], 16],
                                x0,
                                [sar, [shl, ['+', s00, ['*', my, zv]], 3], 3],
                                t0,
                                ['-', ['xor', ['and', ['*', x0, 62209], 65535], 32768], 32768]
                            ],
                            [
                                '$x3',
                                d,
                                off,
                                [sar, [sar, [shl, ['$x18', x0, t0, 3329], 3], 3], 16],
                                ['+', off, 8],
                                [sar, [sar, [shl, ['$x18', x1, t1, 3329], 3], 3], 16]
                            ]
                        ]
                    ],
                    ['set!', p, ['+', p, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_pqmul_run",
            [['$x7', dl, al, bl, spec]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [
                    mode,
                    ['and', spec, 3],
                    k,
                    ['$x21', spec, 2, 7],
                    asb,
                    [shl, ['$x21', spec, 21, 255], 11],
                    dp,
                    ['+', dl, [shl, ['$x21', spec, 5, 255], 11]],
                    ap,
                    ['+', al, [shl, ['$x21', spec, 13, 255], 11]],
                    bp,
                    ['+', bl, [shl, ['$x21', spec, 29, 255], 11]],
                    done,
                    0
                ],
                [
                    '$x12',
                    ['and', [call, "rt_w1d_pqc_hw_flags"], 2],
                    [
                        'set!',
                        done,
                        [
                            call,
                            "rt_pqmul_avx2",
                            dp,
                            ap,
                            bp,
                            ['if', ['<', mode, 2], mode, ['or', 2, [shl, k, 2]]],
                            asb,
                            ['val->i64', [data, "rt_d_pq_mul_zeta"]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', done, 0],
                    [
                        'if',
                        ['<', mode, 2],
                        ['call-void', "rt_w1d_pqmul_dsa", dp, ap, bp, mode],
                        ['call-void', "rt_w1d_pqmul_kem", dp, ap, bp, k, asb, ['val->i64', [data, "rt_d_mlkem_zeta"]]]
                    ]
                ]
            ]
        ]
    ].

%% `i64-vec-pqmul` entrypoints: argument checks, the copying `rt_b_` form and the in-place `rt_fbip_` form.
% local
xa_air_rt_w1d_pqmul_builtins() ->
    [
        [
            routine,
            "rt_w1d_pqmul_chk",
            [[d, val], [a, val], [b, val], [spec, val]],
            '->',
            [i64],
            [
                '$x9',
                [wd, ['val->i64', d], wa, ['val->i64', a], wb, ['val->i64', b], ws, ['val->i64', spec]],
                [
                    '$x11',
                    ['or', ['!=', ['and', wd, 7], 5], ['!=', ['and', ['$x6', wd, -5], 248], 136]],
                    ['call-void', "rt_err_not_i64v", wd],
                    [ret, 0]
                ],
                [
                    '$x11',
                    ['or', ['!=', ['and', wa, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wa], -5], 248], 136]],
                    ['call-void', "rt_err_not_i64v", wa],
                    [ret, 0]
                ],
                [
                    '$x11',
                    ['or', ['!=', ['and', wb, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wb], -5], 248], 136]],
                    ['call-void', "rt_err_not_i64v", wb],
                    [ret, 0]
                ],
                ['if', ['!=', ['and', ws, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [
                    '$x8',
                    [
                        sp,
                        [sar, ws, 3],
                        mode,
                        ['and', sp, 3],
                        k,
                        ['if', ['<', mode, 2], 1, ['$x21', sp, 2, 7]],
                        o,
                        [shl, ['$x21', sp, 5, 255], 8],
                        ao,
                        [shl, ['$x21', sp, 13, 255], 8],
                        as,
                        [shl, ['$x21', sp, 21, 255], 8],
                        bo,
                        [shl, ['$x21', sp, 29, 255], 8]
                    ],
                    [
                        '$x11',
                        ['or', ['u>', sp, 137438953471], ['or', ['==', mode, 3], ['==', k, 0]]],
                        ['call-void', "rt_fatal_str", [data, "rt_d_pq_mul_bad"]],
                        [ret, 0]
                    ],
                    [
                        '$x11',
                        [
                            'or',
                            ['u>', ['+', o, 256], ['$x6', wd, 3]],
                            [
                                'or',
                                ['u>', ['+', ao, ['$x22', ['-', k, 1], as, 256]], [load, i64, ['i64->ptr', wa], 3]],
                                ['u>', ['+', bo, [shl, k, 8]], [load, i64, ['i64->ptr', wb], 3]]
                            ]
                        ],
                        ['call-void', "rt_fatal_str", [data, "rt_d_pq_mul_bad"]],
                        [ret, 0]
                    ],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_b_i64_vec_pqmul",
            [[d, val], [a, val], [b, val], [spec, val]],
            '->',
            [val],
            ['$x13', [call, "rt_w1d_pqmul_chk", d, a, b, spec], [ret, [nil]]],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", 64]],
            [
                '$x8',
                [cnt, ['$x6', ['val->i64', d], 3], totb, ['+', 16, [shl, cnt, 3]], pc, [call, "rt_alloc", totb]],
                [memcpy, ['i64->ptr', pc], ['i64->ptr', ['-', ['val->i64', d], 5]], totb],
                [store, i64, ['i64->ptr', pc], 0, ['and', ['$x6', ['-', ['val->i64', d], 5], 0], -5]],
                [
                    'call-void',
                    "rt_w1d_pqmul_run",
                    ['+', pc, 16],
                    ['+', ['val->i64', a], 11],
                    ['+', ['val->i64', b], 11],
                    [sar, ['val->i64', spec], 3]
                ],
                [ret, ['i64->val', ['or', pc, 5]]]
            ]
        ],
        [
            routine,
            "rt_fbip_i64_vec_pqmul",
            [[d, val], [a, val], [b, val], [spec, val]],
            '->',
            [val],
            ['$x13', [call, "rt_w1d_i64v_inplace", d], [tailcall, "rt_b_i64_vec_pqmul", d, a, b, spec]],
            ['$x13', [call, "rt_w1d_pqmul_chk", d, a, b, spec], [ret, [nil]]],
            [
                'call-void',
                "rt_w1d_pqmul_run",
                ['+', ['val->i64', d], 11],
                ['+', ['val->i64', a], 11],
                ['+', ['val->i64', b], 11],
                [sar, ['val->i64', spec], 3]
            ],
            [ret, d]
        ]
    ].

%% Raw compact NTT and NTT-domain product routine list.
% local
xa_air_rt_w1d_pq_ntt_raw() ->
    xa_append_fast(
        xa_air_rt_w1d_pq_ntt_sw(),
        xa_append_fast(
            xa_air_rt_w1d_pq_ntt_hw(),
            xa_append_fast(
                xa_air_rt_w1d_pq_ntt_builtins(),
                xa_append_fast(xa_air_rt_w1d_pqmul_sw(), xa_air_rt_w1d_pqmul_builtins())
            )
        )
    ).

%% Complete NTT and NTT-domain product routine list merged into `xa-air-rt-w1d-aead-routines` (eagerly expanded).
xa_air_rt_w1d_pq_ntt_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w1d_pq_ntt_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% FIPS 180-4 SHA-512 round constants K[0..79] as (low32 high32) halves (Stage-0 never builds a 64-bit literal).
xa_air_rt_w1d_sha512_k_halves() ->
    [
        [3609767458, 1116352408],
        [602891725, 1899447441],
        [3964484399, 3049323471],
        [2173295548, 3921009573],
        [4081628472, 961987163],
        [3053834265, 1508970993],
        [2937671579, 2453635748],
        [3664609560, 2870763221],
        [2734883394, 3624381080],
        [1164996542, 310598401],
        [1323610764, 607225278],
        [3590304994, 1426881987],
        [4068182383, 1925078388],
        [991336113, 2162078206],
        [633803317, 2614888103],
        [3479774868, 3248222580],
        [2666613458, 3835390401],
        [944711139, 4022224774],
        [2341262773, 264347078],
        [2007800933, 604807628],
        [1495990901, 770255983],
        [1856431235, 1249150122],
        [3175218132, 1555081692],
        [2198950837, 1996064986],
        [3999719339, 2554220882],
        [766784016, 2821834349],
        [2566594879, 2952996808],
        [3203337956, 3210313671],
        [1034457026, 3336571891],
        [2466948901, 3584528711],
        [3758326383, 113926993],
        [168717936, 338241895],
        [1188179964, 666307205],
        [1546045734, 773529912],
        [1522805485, 1294757372],
        [2643833823, 1396182291],
        [2343527390, 1695183700],
        [1014477480, 1986661051],
        [1206759142, 2177026350],
        [344077627, 2456956037],
        [1290863460, 2730485921],
        [3158454273, 2820302411],
        [3505952657, 3259730800],
        [106217008, 3345764771],
        [3606008344, 3516065817],
        [1432725776, 3600352804],
        [1467031594, 4094571909],
        [851169720, 275423344],
        [3100823752, 430227734],
        [1363258195, 506948616],
        [3750685593, 659060556],
        [3785050280, 883997877],
        [3318307427, 958139571],
        [3812723403, 1322822218],
        [2003034995, 1537002063],
        [3602036899, 1747873779],
        [1575990012, 1955562222],
        [1125592928, 2024104815],
        [2716904306, 2227730452],
        [442776044, 2361852424],
        [593698344, 2428436474],
        [3733110249, 2756734187],
        [2999351573, 3204031479],
        [3815920427, 3329325298],
        [3928383900, 3391569614],
        [566280711, 3515267271],
        [3454069534, 3940187606],
        [4000239992, 4118630271],
        [1914138554, 116418474],
        [2731055270, 174292421],
        [3203993006, 289380356],
        [320620315, 460393269],
        [587496836, 685471733],
        [1086792851, 852142971],
        [365543100, 1017036298],
        [2618297676, 1126000580],
        [3409855158, 1288033470],
        [4234509866, 1501505948],
        [987167468, 1607167915],
        [1246189591, 1816402316]
    ].

%% SHA-512 initial hash value H(0) as (low32 high32) halves.
xa_air_rt_w1d_sha512_iv_halves() ->
    [
        [4089235720, 1779033703],
        [2227873595, 3144134277],
        [4271175723, 1013904242],
        [1595750129, 2773480762],
        [2917565137, 1359893119],
        [725511199, 2600822924],
        [4215389547, 528734635],
        [327033209, 1541459225]
    ].

%% SHA-384 initial hash value H(0) as (low32 high32) halves.
xa_air_rt_w1d_sha384_iv_halves() ->
    [
        [3238371032, 3418070365],
        [914150663, 1654270250],
        [812702999, 2438529370],
        [4144912697, 355462360],
        [4290775857, 1731405415],
        [1750603025, 2394180231],
        [1694076839, 3675008525],
        [3204075428, 1203062813]
    ].

%% SHA-512 data: round constants, both initial hash values (little-endian u64 slots) and the lazy HW flag word.
xa_air_rt_w1d_sha512_data() ->
    [
        [data, "rt_d_sha512_k", "raw", xa_air_rt_w1d_kk_rc_bytes(xa_air_rt_w1d_sha512_k_halves(), nil)],
        [data, "rt_d_sha512_iv", "raw", xa_air_rt_w1d_kk_rc_bytes(xa_air_rt_w1d_sha512_iv_halves(), nil)],
        [data, "rt_d_sha384_iv", "raw", xa_air_rt_w1d_kk_rc_bytes(xa_air_rt_w1d_sha384_iv_halves(), nil)],
        [data, "rt_d_sha512_hw_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]]
    ].

%% 64-bit rotate right of the expression `x` by the constant `n`.
xa_air_rt_w1d_rotr64(X, N) ->
    ['or', [shr, X, N], [shl, X, (64 - N)]].

%% Portable `rt_w1d_sha512_block_sw(st, blk, kp)`: expands W[0..79] into a wiped 640-byte stack schedule, then runs
%% a compact 80-round constant-time loop with round constants at `kp`.
xa_air_rt_w1d_sha512_block_routine() ->
    [
        routine,
        "rt_w1d_sha512_block_sw",
        [[st, ptr], [blk, i64], [kp0, ptr]],
        '->',
        nil,
        [attrs, noguard],
        [
            'let',
            [
                [wbuf, ptr, [alloca, 640]],
                [bp, ptr, ['i64->ptr', blk]],
                [kp, ptr, kp0],
                [a, i64, [load, i64, st, 0]],
                [b, i64, [load, i64, st, 8]],
                [c, i64, [load, i64, st, 16]],
                [d, i64, [load, i64, st, 24]],
                [e, i64, [load, i64, st, 32]],
                [f, i64, [load, i64, st, 40]],
                [g, i64, [load, i64, st, 48]],
                [h, i64, [load, i64, st, 56]],
                [woff, i64, 0]
            ],
            [
                while,
                ['<', woff, 128],
                [store, i64, ['ptr+', wbuf, woff], 0, [bswap64, [load, i64, ['ptr+', bp, woff], 0]]],
                ['set!', woff, ['+', woff, 8]]
            ],
            [
                while,
                ['<', woff, 640],
                [
                    'let*',
                    [
                        [wp, ptr, ['ptr+', wbuf, woff]],
                        [y15, i64, [load, i64, wp, -120]],
                        [y2, i64, [load, i64, wp, -16]]
                    ],
                    [
                        store,
                        i64,
                        wp,
                        0,
                        [
                            '+',
                            [load, i64, wp, -128],
                            [load, i64, wp, -56],
                            ['xor', xa_air_rt_w1d_rotr64(y15, 1), xa_air_rt_w1d_rotr64(y15, 8), [shr, y15, 7]],
                            ['xor', xa_air_rt_w1d_rotr64(y2, 19), xa_air_rt_w1d_rotr64(y2, 61), [shr, y2, 6]]
                        ]
                    ],
                    ['set!', woff, ['+', woff, 8]]
                ]
            ],
            ['set!', woff, 0],
            [
                while,
                ['<', woff, 640],
                [
                    'let*',
                    [
                        [
                            t1,
                            i64,
                            [
                                '+',
                                h,
                                ['xor', xa_air_rt_w1d_rotr64(e, 14), xa_air_rt_w1d_rotr64(e, 18), xa_air_rt_w1d_rotr64(e, 41)],
                                ['xor', g, ['and', e, ['xor', f, g]]],
                                [load, i64, ['ptr+', kp, woff], 0],
                                [load, i64, ['ptr+', wbuf, woff], 0]
                            ]
                        ],
                        [
                            t2,
                            i64,
                            [
                                '+',
                                ['xor', xa_air_rt_w1d_rotr64(a, 28), xa_air_rt_w1d_rotr64(a, 34), xa_air_rt_w1d_rotr64(a, 39)],
                                ['or', ['and', a, b], ['and', c, ['or', a, b]]]
                            ]
                        ]
                    ],
                    ['set!', h, g],
                    ['set!', g, f],
                    ['set!', f, e],
                    ['set!', e, ['+', d, t1]],
                    ['set!', d, c],
                    ['set!', c, b],
                    ['set!', b, a],
                    ['set!', a, ['+', t1, t2]]
                ],
                ['set!', woff, ['+', woff, 8]]
            ],
            [store, i64, st, 0, ['+', [load, i64, st, 0], a]],
            [store, i64, st, 8, ['+', [load, i64, st, 8], b]],
            [store, i64, st, 16, ['+', [load, i64, st, 16], c]],
            [store, i64, st, 24, ['+', [load, i64, st, 24], d]],
            [store, i64, st, 32, ['+', [load, i64, st, 32], e]],
            [store, i64, st, 40, ['+', [load, i64, st, 40], f]],
            [store, i64, st, 48, ['+', [load, i64, st, 48], g]],
            [store, i64, st, 56, ['+', [load, i64, st, 56], h]],
            ['call-void', "rt_w1d_aead_zero_buf", wbuf, 640]
        ]
    ].

%% SHA-512 multi-block driver, padding/finalization and the `bytes-sha512` / `bytes-sha384` builtin entrypoints.
% local
xa_air_rt_w1d_sha512_drivers() ->
    [
        [
            routine,
            "rt_w1d_sha512_hw_flags",
            nil,
            i64,
            [
                'let*',
                [[p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha512_hw_flags"]]]], [f, i64, [load, i64, p, 0]]],
                ['if', ['!=', f, 0], [ret, f]],
                ['$x9', [v, [call, "rt_sha512_hw_probe", 0]], [store, i64, p, 0, v], [ret, v]]
            ]
        ],
        [
            routine,
            "rt_w1d_sha512_blocks",
            [[st, ptr], ['$x7', blk, n]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [kp, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha512_k"]]]],
                    ['$x2', fl, [call, "rt_w1d_sha512_hw_flags"], i, 0]
                ],
                [
                    'if',
                    ['and', ['>', n, 0], ['!=', ['and', fl, 4], 0]],
                    [
                        '$x15',
                        ['==', [call, "rt_sha512_blocks_avx512", ['ptr->i64', st], blk, n, ['ptr->i64', kp]], 1],
                        i,
                        n
                    ]
                ],
                [
                    'if',
                    ['and', ['<', i, n], ['!=', ['and', fl, 2], 0]],
                    ['$x15', ['==', [call, "rt_sha512_blocks_hw", ['ptr->i64', st], blk, n, ['ptr->i64', kp]], 1], i, n]
                ],
                [
                    while,
                    ['<', i, n],
                    ['call-void', "rt_w1d_sha512_block_sw", st, ['+', blk, [shl, i, 7]], kp],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_sha512_raw",
            [['$x7', mp, mlen, op, olen]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [
                        iv,
                        ptr,
                        [
                            'i64->ptr',
                            [
                                'if',
                                ['==', olen, 48],
                                ['val->i64', [data, "rt_d_sha384_iv"]],
                                ['val->i64', [data, "rt_d_sha512_iv"]]
                            ]
                        ]
                    ],
                    [scr, ptr, [alloca, 320]],
                    [st, ptr, scr],
                    [blk, ptr, ['ptr+', scr, 64]],
                    ['$x2', nfull, [shr, mlen, 7], 'rem', ['and', mlen, 127], i, 0]
                ],
                [memcpy, st, iv, 64],
                ['call-void', "rt_w1d_sha512_blocks", st, mp, nfull],
                [memset, blk, [trunc, i8, 0], 256],
                [memcpy, blk, ['i64->ptr', ['+', mp, [shl, nfull, 7]]], 'rem'],
                [store, i8, blk, 'rem', [trunc, i8, 128]],
                [
                    '$x9',
                    [nb, ['if', ['>=', 'rem', 112], 2, 1]],
                    [
                        '$x3',
                        blk,
                        ['-', [shl, nb, 7], 16],
                        [bswap64, [shr, mlen, 61]],
                        ['-', [shl, nb, 7], 8],
                        [bswap64, [shl, mlen, 3]]
                    ],
                    ['call-void', "rt_w1d_sha512_blocks", st, ['ptr->i64', blk], nb]
                ],
                [
                    'let',
                    [[o, ptr, ['i64->ptr', op]]],
                    [while, ['<', i, olen], [store, i64, o, i, [bswap64, [load, i64, st, i]]], ['set!', i, ['+', i, 8]]]
                ],
                [memset, scr, [trunc, i8, 0], 320]
            ]
        ],
        [
            routine,
            "rt_w1d_sha512_str",
            [[s, val], [olen, i64]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    ['call-void', "rt_w1d_sb_charge", ['+', 1, [shr, [load, i64, ['i64->ptr', ['-', ws, 2]], 8], 7]]]
                ],
                [
                    'let*',
                    [[out, val, [call, "rt_str_alloc", olen]], [os, i64, ['-', ['val->i64', s], 2]]],
                    [
                        'call-void',
                        "rt_w1d_sha512_raw",
                        ['+', os, 16],
                        [load, i64, ['i64->ptr', os], 8],
                        ['+', ['-', ['val->i64', out], 2], 16],
                        olen
                    ],
                    [ret, out]
                ]
            ]
        ],
        [routine, "rt_b_bytes_sha512", [[s, val]], '->', [val], [tailcall, "rt_w1d_sha512_str", s, 64]],
        [routine, "rt_b_bytes_sha384", [[s, val]], '->', [val], [tailcall, "rt_w1d_sha512_str", s, 48]]
    ].

%% Raw compact SHA-512 / SHA-384 routine list.
% local
xa_air_rt_w1d_sha512_raw() ->
    al_cons(xa_air_rt_w1d_sha512_block_routine(), xa_air_rt_w1d_sha512_drivers()).

%% Complete SHA-512 / SHA-384 routine list merged into `xa-air-rt-w1d-aead-routines` (eagerly expanded).
xa_air_rt_w1d_sha512_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w1d_sha512_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% The cached ECC HW flag word and the field VM error string.
xa_air_rt_w1d_ecc_data() ->
    [
        [data, "rt_d_ecc_hw_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]],
        [data, "rt_d_ecc_bad", "string", "i64-vec-ecc: invalid instruction, lane range or code range\n"]
    ].

%% Portable 4 x 64-bit field arithmetic (part 1): 8-word schoolbook product and GF(2^255 - 19) fold/reduce.
% local
xa_air_rt_w1d_ecc_arith_lo() ->
    [
        [
            routine,
            "rt_w1d_ecc_prod",
            [['$x7', tp, ap, bp]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[true, ptr, ['i64->ptr', tp]], [a, ptr, ['i64->ptr', ap]], [b, ptr, ['i64->ptr', bp]], [i, i64, 0]],
                ['$x3', true, 0, 0, 8, 0, 16, 0, 24, 0],
                [
                    while,
                    ['<', i, 32],
                    [
                        '$x9',
                        [bi, [load, i64, b, i], c, 0, j, 0],
                        [
                            while,
                            ['<', j, 32],
                            [
                                '$x8',
                                [
                                    aj,
                                    [load, i64, a, j],
                                    x,
                                    [load, i64, true, ['+', i, j]],
                                    s,
                                    ['+', x, ['*', aj, bi]],
                                    s2,
                                    ['+', s, c]
                                ],
                                [store, i64, true, ['+', i, j], s2],
                                [
                                    'set!',
                                    c,
                                    ['+', [umulh, aj, bi], ['+', [select, ['u<', s, x], 1, 0], [select, ['u<', s2, s], 1, 0]]]
                                ]
                            ],
                            ['set!', j, ['+', j, 8]]
                        ],
                        [store, i64, true, ['+', i, 32], c]
                    ],
                    ['set!', i, ['+', i, 8]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_fold25519",
            [['$x7', dp, k]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[d, ptr, ['i64->ptr', dp]], ['$x2', c, k, r, 0]],
                [
                    while,
                    ['<', r, 2],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['<', i, 32],
                            [
                                '$x9',
                                [s, ['+', [load, i64, d, i], c]],
                                [store, i64, d, i, s],
                                ['set!', c, [select, ['u<', s, c], 1, 0]]
                            ],
                            ['set!', i, ['+', i, 8]]
                        ]
                    ],
                    ['set!', c, ['*', c, 38]],
                    ['set!', r, ['+', r, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_unfold25519",
            [['$x7', dp, k]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[d, ptr, ['i64->ptr', dp]], ['$x2', c, k, r, 0]],
                [
                    while,
                    ['<', r, 2],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['<', i, 32],
                            [
                                '$x9',
                                [x, [load, i64, d, i]],
                                [store, i64, d, i, ['-', x, c]],
                                ['set!', c, [select, ['u<', x, c], 1, 0]]
                            ],
                            ['set!', i, ['+', i, 8]]
                        ]
                    ],
                    ['set!', c, ['*', c, 38]],
                    ['set!', r, ['+', r, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_red25519",
            [['$x7', dp, tp]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[d, ptr, ['i64->ptr', dp]], [true, ptr, ['i64->ptr', tp]], ['$x2', c, 0, i, 0]],
                [
                    while,
                    ['<', i, 32],
                    [
                        '$x8',
                        [
                            h,
                            [load, i64, true, ['+', i, 32]],
                            x,
                            [load, i64, true, i],
                            s,
                            ['+', x, ['*', h, 38]],
                            s2,
                            ['+', s, c]
                        ],
                        [store, i64, d, i, s2],
                        [
                            'set!',
                            c,
                            ['+', [umulh, h, 38], ['+', [select, ['u<', s, x], 1, 0], [select, ['u<', s2, s], 1, 0]]]
                        ]
                    ],
                    ['set!', i, ['+', i, 8]]
                ],
                ['call-void', "rt_w1d_ecc_fold25519", dp, ['*', c, 38]]
            ]
        ]
    ].

%% Portable 4 x 64-bit field arithmetic (part 2): P-256 Montgomery reduction (m = t[i] since -p^-1 = 1 mod 2^64)
%% and portable add, sub, mul, sqr entrypoints.
% local
xa_air_rt_w1d_ecc_arith_hi() ->
    [
        [
            routine,
            "rt_w1d_ecc_pw",
            [[i, i64]],
            i64,
            [
                ret,
                [
                    select,
                    ['==', i, 0],
                    -1,
                    [select, ['==', i, 1], 4294967295, [select, ['==', i, 2], 0, -4294967295]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_csubp",
            [['$x7', dp, sp, top]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [d, ptr, ['i64->ptr', dp]],
                    [s, ptr, ['i64->ptr', sp]],
                    [u, ptr, [alloca, 32]],
                    ['$x2', w, 0, i, 0]
                ],
                [
                    while,
                    ['<', i, 4],
                    [
                        '$x8',
                        [x, [load, i64, s, [shl, i, 3]], pj, [call, "rt_w1d_ecc_pw", i], y, ['-', x, pj]],
                        [store, i64, u, [shl, i, 3], ['-', y, w]],
                        ['set!', w, ['+', [select, ['u<', x, pj], 1, 0], [select, ['u<', y, w], 1, 0]]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    '$x9',
                    [keep, ['-', 0, [select, ['u<', top, w], 1, 0]], j, 0],
                    [
                        while,
                        ['<', j, 32],
                        [
                            'let',
                            [[x, i64, [load, i64, s, j]], [y, i64, [load, i64, u, j]]],
                            [store, i64, d, j, ['xor', y, ['and', keep, ['xor', x, y]]]],
                            [store, i64, u, j, 0]
                        ],
                        ['set!', j, ['+', j, 8]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_redp256",
            [['$x7', dp, tp]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[true, ptr, ['i64->ptr', tp]], ['$x2', top, 0, i, 0]],
                [
                    while,
                    ['<', i, 4],
                    [
                        '$x9',
                        [m, [load, i64, true, [shl, i, 3]], c, 0, j, 0],
                        [
                            while,
                            ['<', j, 4],
                            [
                                '$x8',
                                [
                                    pj,
                                    [call, "rt_w1d_ecc_pw", j],
                                    o,
                                    [shl, ['+', i, j], 3],
                                    x,
                                    [load, i64, true, o],
                                    s,
                                    ['+', x, ['*', m, pj]],
                                    s2,
                                    ['+', s, c]
                                ],
                                [store, i64, true, o, s2],
                                [
                                    'set!',
                                    c,
                                    ['+', [umulh, m, pj], ['+', [select, ['u<', s, x], 1, 0], [select, ['u<', s2, s], 1, 0]]]
                                ]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ],
                        [
                            '$x9',
                            [k, [shl, ['+', i, 4], 3]],
                            [
                                while,
                                ['<', k, 64],
                                [
                                    '$x9',
                                    [s, ['+', [load, i64, true, k], c]],
                                    [store, i64, true, k, s],
                                    ['set!', c, [select, ['u<', s, c], 1, 0]]
                                ],
                                ['set!', k, ['+', k, 8]]
                            ]
                        ],
                        ['$x23', top, c]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                ['call-void', "rt_w1d_ecc_csubp", dp, ['+', tp, 32], top]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_add",
            [['$x7', dp, ap, bp, f]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [d, ptr, ['i64->ptr', dp]],
                    [a, ptr, ['i64->ptr', ap]],
                    [b, ptr, ['i64->ptr', bp]],
                    ['$x2', c, 0, i, 0]
                ],
                [
                    while,
                    ['<', i, 32],
                    [
                        '$x8',
                        [x, [load, i64, a, i], s, ['+', x, [load, i64, b, i]], s2, ['+', s, c]],
                        [store, i64, d, i, s2],
                        ['set!', c, ['+', [select, ['u<', s, x], 1, 0], [select, ['u<', s2, s], 1, 0]]]
                    ],
                    ['set!', i, ['+', i, 8]]
                ],
                [
                    'if',
                    ['==', f, 0],
                    ['call-void', "rt_w1d_ecc_fold25519", dp, ['*', c, 38]],
                    ['call-void', "rt_w1d_ecc_csubp", dp, dp, c]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_sub",
            [['$x7', dp, ap, bp, f]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [d, ptr, ['i64->ptr', dp]],
                    [a, ptr, ['i64->ptr', ap]],
                    [b, ptr, ['i64->ptr', bp]],
                    ['$x2', w, 0, i, 0]
                ],
                [
                    while,
                    ['<', i, 32],
                    [
                        '$x8',
                        [x, [load, i64, a, i], y, [load, i64, b, i], z, ['-', x, y]],
                        [store, i64, d, i, ['-', z, w]],
                        ['set!', w, ['+', [select, ['u<', x, y], 1, 0], [select, ['u<', z, w], 1, 0]]]
                    ],
                    ['set!', i, ['+', i, 8]]
                ],
                [
                    '$x13',
                    f,
                    ['call-void', "rt_w1d_ecc_unfold25519", dp, ['*', w, 38]],
                    [
                        '$x9',
                        [m, ['-', 0, w], c, 0, j, 0],
                        [
                            while,
                            ['<', j, 4],
                            [
                                '$x8',
                                [
                                    x,
                                    [load, i64, d, [shl, j, 3]],
                                    s,
                                    ['+', x, ['and', m, [call, "rt_w1d_ecc_pw", j]]],
                                    s2,
                                    ['+', s, c]
                                ],
                                [store, i64, d, [shl, j, 3], s2],
                                ['set!', c, ['+', [select, ['u<', s, x], 1, 0], [select, ['u<', s2, s], 1, 0]]]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_mul",
            [['$x7', dp, ap, bp, f, tp]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_w1d_ecc_prod", tp, ap, bp],
            [
                'if',
                ['==', f, 0],
                ['call-void', "rt_w1d_ecc_red25519", dp, tp],
                ['call-void', "rt_w1d_ecc_redp256", dp, tp]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_sqr",
            [['$x7', dp, ap, n, f, tp]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [src, ap, k, 0],
                [
                    while,
                    ['<', k, n],
                    ['call-void', "rt_w1d_ecc_prod", tp, src, src],
                    [
                        'if',
                        ['==', f, 0],
                        ['call-void', "rt_w1d_ecc_red25519", dp, tp],
                        ['call-void', "rt_w1d_ecc_redp256", dp, tp]
                    ],
                    ['set!', src, dp],
                    ['set!', k, ['+', k, 1]]
                ]
            ]
        ]
    ].

%% Slot moves and conversions of the field VM: masked swap / move / table scan, limb packing and canonical unpacking.
% local
xa_air_rt_w1d_ecc_moves() ->
    [
        [
            routine,
            "rt_w1d_ecc_cswap",
            [['$x7', ap, bp, n, m]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[a, ptr, ['i64->ptr', ap]], [b, ptr, ['i64->ptr', bp]], [i, i64, 0]],
                [
                    while,
                    ['<', i, n],
                    [
                        '$x8',
                        [o, [shl, i, 3], x, [load, i64, a, o], y, [load, i64, b, o], z, ['and', m, ['xor', x, y]]],
                        [store, i64, a, o, ['xor', x, z]],
                        [store, i64, b, o, ['xor', y, z]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_cmov",
            [['$x7', dp, ap, n, m]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[d, ptr, ['i64->ptr', dp]], [a, ptr, ['i64->ptr', ap]]],
                [
                    'if',
                    ['u>', dp, ap],
                    [
                        '$x9',
                        [i, n],
                        [
                            while,
                            ['>', i, 0],
                            ['set!', i, ['-', i, 1]],
                            [
                                '$x8',
                                [o, [shl, i, 3], x, [load, i64, d, o]],
                                [store, i64, d, o, ['xor', x, ['and', m, ['xor', x, [load, i64, a, o]]]]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['<', i, n],
                            [
                                '$x8',
                                [o, [shl, i, 3], x, [load, i64, d, o]],
                                [store, i64, d, o, ['xor', x, ['and', m, ['xor', x, [load, i64, a, o]]]]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_lookup",
            [['$x7', dp, tp, n, e, k]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[d, ptr, ['i64->ptr', dp]], [j, i64, 0]],
                [while, ['<', j, n], [store, i64, d, [shl, j, 3], 0], ['set!', j, ['+', j, 1]]],
                [
                    'let',
                    [[i, i64, 0]],
                    [
                        while,
                        ['<', i, e],
                        [
                            'let*',
                            [
                                ['$x2', x, ['xor', i, k], m, ['-', [shr, ['or', x, ['-', 0, x]], 63], 1]],
                                [a, ptr, ['i64->ptr', ['+', tp, [shl, ['*', i, n], 3]]]],
                                [q, i64, 0]
                            ],
                            [
                                while,
                                ['<', q, n],
                                [
                                    '$x8',
                                    [o, [shl, q, 3], v, [load, i64, d, o]],
                                    [store, i64, d, o, ['xor', v, ['and', m, ['xor', v, [load, i64, a, o]]]]]
                                ],
                                ['$x23', q, 1]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_pack",
            [['$x7', dp, ap, f, tp]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [d, ptr, ['i64->ptr', dp]],
                    [a, ptr, ['i64->ptr', ap]],
                    [w, ptr, ['i64->ptr', tp]],
                    ['$x2', r, ['+', 51, f], i, 0]
                ],
                ['$x3', w, 0, 0, 8, 0, 16, 0, 24, 0, 32, 0],
                [
                    while,
                    ['<', i, 5],
                    [
                        '$x8',
                        [
                            x,
                            ['and', [load, i64, a, [shl, i, 3]], 4503599627370495],
                            s,
                            ['*', i, r],
                            o,
                            ['and', s, 63],
                            k,
                            [shl, [shr, s, 6], 3],
                            lo,
                            [shl, x, o],
                            hi,
                            [shr, [shr, x, 1], ['-', 63, o]],
                            y,
                            [load, i64, w, k],
                            s1,
                            ['+', y, lo],
                            c,
                            ['+', hi, [select, ['u<', s1, y], 1, 0]],
                            q,
                            ['+', k, 8]
                        ],
                        [store, i64, w, k, s1],
                        [
                            while,
                            ['<', q, 40],
                            [
                                '$x9',
                                [z, ['+', [load, i64, w, q], c]],
                                [store, i64, w, q, z],
                                ['set!', c, [select, ['u<', z, c], 1, 0]]
                            ],
                            ['set!', q, ['+', q, 8]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    '$x13',
                    f,
                    [
                        '$x9',
                        [h, ['$x20', [shr, [load, i64, w, 24], 63], [load, i64, w, 32], 1]],
                        [store, i64, w, 24, ['and', [load, i64, w, 24], 9223372036854775807]],
                        ['call-void', "rt_w1d_ecc_fold25519", tp, ['*', h, 19]]
                    ],
                    [
                        '$x9',
                        [h, [load, i64, w, 32], c, 0, j, 0],
                        [
                            while,
                            ['<', j, 4],
                            [
                                '$x8',
                                [pj, [call, "rt_w1d_ecc_pw", j], x, [load, i64, w, [shl, j, 3]], lo, ['*', h, pj], y, ['-', x, lo]],
                                [store, i64, w, [shl, j, 3], ['-', y, c]],
                                [
                                    'set!',
                                    c,
                                    ['+', [umulh, h, pj], ['+', [select, ['u<', x, lo], 1, 0], [select, ['u<', y, c], 1, 0]]]
                                ]
                            ],
                            ['set!', j, ['+', j, 1]]
                        ],
                        ['call-void', "rt_w1d_ecc_csubp", tp, tp, ['-', h, c]]
                    ]
                ],
                [memcpy, d, w, 32],
                [store, i64, w, 32, 0]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_unpack",
            [['$x7', dp, ap, f, tp]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[d, ptr, ['i64->ptr', dp]], [w, ptr, ['i64->ptr', tp]]],
                [memcpy, w, ['i64->ptr', ap], 32],
                [
                    '$x13',
                    f,
                    [
                        '$x9',
                        [h, [shr, [load, i64, w, 24], 63]],
                        [store, i64, w, 24, ['and', [load, i64, w, 24], 9223372036854775807]],
                        ['call-void', "rt_w1d_ecc_fold25519", tp, ['*', h, 19]],
                        [
                            '$x8',
                            [
                                v0,
                                [load, i64, w, 0],
                                v1,
                                [load, i64, w, 8],
                                v2,
                                [load, i64, w, 16],
                                v3,
                                [load, i64, w, 24],
                                s0,
                                ['+', v0, 19],
                                c0,
                                [select, ['u<', s0, v0], 1, 0],
                                s1,
                                ['+', v1, c0],
                                c1,
                                [select, ['u<', s1, v1], 1, 0],
                                s2,
                                ['+', v2, c1],
                                c2,
                                [select, ['u<', s2, v2], 1, 0],
                                s3,
                                ['+', v3, c2],
                                m,
                                ['-', 0, [shr, s3, 63]],
                                x0,
                                ['xor', v0, ['and', m, ['xor', v0, s0]]],
                                x1,
                                ['xor', v1, ['and', m, ['xor', v1, s1]]],
                                x2,
                                ['xor', v2, ['and', m, ['xor', v2, s2]]],
                                x3,
                                ['and', ['xor', v3, ['and', m, ['xor', v3, s3]]], 9223372036854775807],
                                k,
                                2251799813685247
                            ],
                            [
                                '$x3',
                                d,
                                0,
                                ['and', x0, k],
                                8,
                                ['and', ['$x20', [shr, x0, 51], x1, 13], k],
                                16,
                                ['and', ['$x20', [shr, x1, 38], x2, 26], k],
                                24,
                                ['and', ['$x20', [shr, x2, 25], x3, 39], k],
                                32,
                                [shr, x3, 12]
                            ]
                        ]
                    ],
                    [
                        '$x8',
                        [
                            v0,
                            [load, i64, w, 0],
                            v1,
                            [load, i64, w, 8],
                            v2,
                            [load, i64, w, 16],
                            v3,
                            [load, i64, w, 24],
                            k,
                            4503599627370495
                        ],
                        [
                            '$x3',
                            d,
                            0,
                            ['and', v0, k],
                            8,
                            ['and', ['$x20', [shr, v0, 52], v1, 12], k],
                            16,
                            ['and', ['$x20', [shr, v1, 40], v2, 24], k],
                            24,
                            ['and', ['$x20', [shr, v2, 28], v3, 36], k],
                            32,
                            [shr, v3, 16]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Field VM HW flag cache and non-arithmetic op dispatcher (ops 4..11).
% local
xa_air_rt_w1d_ecc_vm_ops() ->
    [
        [
            routine,
            "rt_w1d_ecc_hw_flags",
            nil,
            i64,
            [
                'let*',
                [[p, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_ecc_hw_flags"]]]], [f, i64, [load, i64, p, 0]]],
                ['if', ['!=', f, 0], [ret, f]],
                ['$x9', [v, [call, "rt_ecc_hw_probe", 0]], [store, i64, p, 0, v], [ret, v]]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_ok",
            [['$x7', w, n, cl]],
            i64,
            [
                '$x8',
                [
                    op,
                    ['and', w, 31],
                    d,
                    ['and', [shr, w, 6], 8191],
                    a,
                    ['and', [shr, w, 19], 65535],
                    b,
                    ['and', [shr, w, 35], 8191],
                    c0,
                    ['and', [shr, w, 48], 255],
                    e,
                    [shr, w, 56],
                    cn,
                    [shl, ['+', c0, [select, ['==', c0, 0], 1, 0]], 2],
                    dn,
                    [
                        select,
                        ['==', op, 4],
                        1,
                        [
                            select,
                            ['==', op, 7],
                            5,
                            [select, ['or', ['==', op, 5], ['or', ['==', op, 8], ['or', ['==', op, 9], ['==', op, 10]]]], cn, 4]
                        ]
                    ],
                    an,
                    [
                        select,
                        ['or', ['==', op, 4], ['or', ['==', op, 5], ['==', op, 10]]],
                        cn,
                        [select, ['==', op, 6], 5, 4]
                    ],
                    bn,
                    [
                        select,
                        ['==', op, 4],
                        cn,
                        [select, ['or', ['==', op, 5], ['or', ['==', op, 9], ['==', op, 11]]], 1, 0]
                    ],
                    cv,
                    [shl, ['+', a, ['*', [shr, cn, 2], [select, ['==', op, 9], e, 1]]], 5],
                    aok,
                    [
                        select,
                        ['or', ['==', op, 8], ['==', op, 9]],
                        [select, ['u<=', cv, cl], 1, 0],
                        [select, ['u<=', ['+', a, an], n], 1, 0]
                    ]
                ],
                [
                    ret,
                    [
                        'and',
                        [select, ['and', ['u<', op, 12], ['u>=', op, 4]], 1, 0],
                        [
                            'and',
                            [select, ['u<=', ['+', d, dn], n], 1, 0],
                            ['and', aok, [select, ['u<=', ['+', b, bn], n], 1, 0]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Portable point-doubling and mixed-addition fallbacks for `pdbl` (op 12) and `pmadd` (op 13).
% local
xa_air_rt_w1d_ecc_pt_sw() ->
    [
        [
            routine,
            "rt_w1d_ecc_p256_dbl_sw",
            [['$x7', pp, cnt]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [st, ptr, [alloca, 288]],
                    [
                        '$x2',
                        t0,
                        ['ptr->i64', st],
                        t1,
                        ['+', t0, 32],
                        t2,
                        ['+', t0, 64],
                        t3,
                        ['+', t0, 96],
                        t4,
                        ['+', t0, 128],
                        t5,
                        ['+', t0, 160],
                        t6,
                        ['+', t0, 192],
                        tp,
                        ['+', t0, 224],
                        px,
                        pp,
                        py,
                        ['+', pp, 32],
                        pz,
                        ['+', pp, 64],
                        i,
                        0
                    ]
                ],
                [
                    while,
                    ['<', i, cnt],
                    ['call-void', "rt_w1d_ecc_sqr", t0, pz, 1, 1, tp],
                    ['call-void', "rt_w1d_ecc_sqr", t1, py, 1, 1, tp],
                    ['call-void', "rt_w1d_ecc_mul", t2, px, t1, 1, tp],
                    ['call-void', "rt_w1d_ecc_sub", t3, px, t0, 1],
                    ['call-void', "rt_w1d_ecc_add", t4, px, t0, 1],
                    ['call-void', "rt_w1d_ecc_mul", t3, t3, t4, 1, tp],
                    ['call-void', "rt_w1d_ecc_add", t4, t3, t3, 1],
                    ['call-void', "rt_w1d_ecc_add", t3, t4, t3, 1],
                    ['call-void', "rt_w1d_ecc_add", t4, t2, t2, 1],
                    ['call-void', "rt_w1d_ecc_add", t4, t4, t4, 1],
                    ['call-void', "rt_w1d_ecc_add", t5, t4, t4, 1],
                    ['call-void', "rt_w1d_ecc_sqr", t6, t3, 1, 1, tp],
                    ['call-void', "rt_w1d_ecc_sub", px, t6, t5, 1],
                    ['call-void', "rt_w1d_ecc_mul", t5, py, pz, 1, tp],
                    ['call-void', "rt_w1d_ecc_add", pz, t5, t5, 1],
                    ['call-void', "rt_w1d_ecc_sub", t5, t4, px, 1],
                    ['call-void', "rt_w1d_ecc_mul", t5, t3, t5, 1, tp],
                    ['call-void', "rt_w1d_ecc_sqr", t6, t1, 1, 1, tp],
                    ['call-void', "rt_w1d_ecc_add", t6, t6, t6, 1],
                    ['call-void', "rt_w1d_ecc_add", t6, t6, t6, 1],
                    ['call-void', "rt_w1d_ecc_add", t6, t6, t6, 1],
                    ['call-void', "rt_w1d_ecc_sub", py, t5, t6, 1],
                    ['$x23', i, 1]
                ],
                [memset, st, 0, 288]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_p256_madd_sw",
            [['$x7', pp, qp, neg, out_r]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [st, ptr, [alloca, 352]],
                    [
                        '$x2',
                        t0,
                        ['ptr->i64', st],
                        t1,
                        ['+', t0, 32],
                        t2,
                        ['+', t0, 64],
                        t3,
                        ['+', t0, 96],
                        t4,
                        ['+', t0, 128],
                        t5,
                        ['+', t0, 160],
                        t6,
                        ['+', t0, 192],
                        qye,
                        ['+', t0, 224],
                        z0,
                        ['+', t0, 256],
                        tp,
                        ['+', t0, 288],
                        px,
                        pp,
                        py,
                        ['+', pp, 32],
                        pz,
                        ['+', pp, 64],
                        qx,
                        qp,
                        qy,
                        ['+', qp, 32],
                        m,
                        ['-', 0, ['and', neg, 1]]
                    ]
                ],
                [memset, ['i64->ptr', z0], 0, 32],
                ['call-void', "rt_w1d_ecc_sub", t0, z0, qy, 1],
                [memcpy, ['i64->ptr', qye], ['i64->ptr', qy], 32],
                ['call-void', "rt_w1d_ecc_cmov", qye, t0, 4, m],
                ['call-void', "rt_w1d_ecc_sqr", t0, pz, 1, 1, tp],
                ['call-void', "rt_w1d_ecc_mul", t1, qx, t0, 1, tp],
                ['call-void', "rt_w1d_ecc_mul", t2, pz, t0, 1, tp],
                ['call-void', "rt_w1d_ecc_mul", t2, qye, t2, 1, tp],
                ['call-void', "rt_w1d_ecc_sub", t0, t1, px, 1],
                ['call-void', "rt_w1d_ecc_sub", t1, t2, py, 1],
                [
                    '$x9',
                    [rnz, ['or', ['or', ['$x6', t1, 0], ['$x6', t1, 8]], ['or', ['$x6', t1, 16], ['$x6', t1, 24]]]],
                    ['call-void', "rt_w1d_ecc_sqr", t2, t0, 1, 1, tp],
                    ['call-void', "rt_w1d_ecc_mul", t3, t0, t2, 1, tp],
                    ['call-void', "rt_w1d_ecc_mul", t4, px, t2, 1, tp],
                    ['call-void', "rt_w1d_ecc_sqr", t5, t1, 1, 1, tp],
                    ['call-void', "rt_w1d_ecc_sub", t5, t5, t3, 1],
                    ['call-void', "rt_w1d_ecc_add", t6, t4, t4, 1],
                    ['call-void', "rt_w1d_ecc_sub", px, t5, t6, 1],
                    ['call-void', "rt_w1d_ecc_sub", t5, t4, px, 1],
                    ['call-void', "rt_w1d_ecc_mul", t5, t1, t5, 1, tp],
                    ['call-void', "rt_w1d_ecc_mul", t6, py, t3, 1, tp],
                    ['call-void', "rt_w1d_ecc_sub", py, t5, t6, 1],
                    ['call-void', "rt_w1d_ecc_mul", pz, pz, t0, 1, tp],
                    [
                        '$x8',
                        [
                            znz,
                            ['or', ['or', ['$x6', pz, 0], ['$x6', pz, 8]], ['or', ['$x6', pz, 16], ['$x6', pz, 24]]],
                            zz,
                            ['xor', [shr, ['or', znz, ['-', 0, znz]], 63], 1],
                            rz,
                            ['xor', [shr, ['or', rnz, ['-', 0, rnz]], 63], 1]
                        ],
                        [store, i64, ['i64->ptr', out_r], 0, ['or', zz, [shl, rz, 1]]]
                    ]
                ],
                [memset, st, 0, 352]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_ed_dbl_sw",
            [['$x7', pp, cnt, want_t]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [st, ptr, [alloca, 288]],
                    [
                        '$x2',
                        ta,
                        ['ptr->i64', st],
                        tb,
                        ['+', ta, 32],
                        tc,
                        ['+', ta, 64],
                        te,
                        ['+', ta, 96],
                        tf,
                        ['+', ta, 128],
                        tg,
                        ['+', ta, 160],
                        th,
                        ['+', ta, 192],
                        tp,
                        ['+', ta, 224],
                        px,
                        pp,
                        py,
                        ['+', pp, 32],
                        pz,
                        ['+', pp, 64],
                        pt,
                        ['+', pp, 96],
                        i,
                        0
                    ]
                ],
                [
                    while,
                    ['<', i, cnt],
                    ['call-void', "rt_w1d_ecc_sqr", ta, px, 1, 0, tp],
                    ['call-void', "rt_w1d_ecc_sqr", tb, py, 1, 0, tp],
                    ['call-void', "rt_w1d_ecc_sqr", tc, pz, 1, 0, tp],
                    ['call-void', "rt_w1d_ecc_add", tc, tc, tc, 0],
                    ['call-void', "rt_w1d_ecc_add", th, ta, tb, 0],
                    ['call-void', "rt_w1d_ecc_add", te, px, py, 0],
                    ['call-void', "rt_w1d_ecc_sqr", te, te, 1, 0, tp],
                    ['call-void', "rt_w1d_ecc_sub", te, th, te, 0],
                    ['call-void', "rt_w1d_ecc_sub", tg, ta, tb, 0],
                    ['call-void', "rt_w1d_ecc_add", tf, tc, tg, 0],
                    ['call-void', "rt_w1d_ecc_mul", px, te, tf, 0, tp],
                    ['call-void', "rt_w1d_ecc_mul", py, tg, th, 0, tp],
                    ['call-void', "rt_w1d_ecc_mul", pz, tf, tg, 0, tp],
                    ['$x23', i, 1]
                ],
                ['$x12', want_t, ['call-void', "rt_w1d_ecc_mul", pt, te, th, 0, tp]],
                [memset, st, 0, 288]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_ed_add_sw",
            [['$x7', pp, qp, neg, flags]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [st, ptr, [alloca, 384]],
                    [
                        '$x2',
                        ta,
                        ['ptr->i64', st],
                        tb,
                        ['+', ta, 32],
                        tc,
                        ['+', ta, 64],
                        td,
                        ['+', ta, 96],
                        te,
                        ['+', ta, 128],
                        tf,
                        ['+', ta, 160],
                        tg,
                        ['+', ta, 192],
                        th,
                        ['+', ta, 224],
                        q0,
                        ['+', ta, 256],
                        q1,
                        ['+', ta, 288],
                        tp,
                        ['+', ta, 320],
                        px,
                        pp,
                        py,
                        ['+', pp, 32],
                        pz,
                        ['+', pp, 64],
                        pt,
                        ['+', pp, 96],
                        m,
                        ['-', 0, ['and', neg, 1]]
                    ]
                ],
                [memcpy, ['i64->ptr', q0], ['i64->ptr', qp], 32],
                [memcpy, ['i64->ptr', q1], ['i64->ptr', ['+', qp, 32]], 32],
                ['call-void', "rt_w1d_ecc_cswap", q0, q1, 4, m],
                ['call-void', "rt_w1d_ecc_sub", ta, py, px, 0],
                ['call-void', "rt_w1d_ecc_add", tb, py, px, 0],
                ['call-void', "rt_w1d_ecc_mul", ta, ta, q1, 0, tp],
                ['call-void', "rt_w1d_ecc_mul", tb, tb, q0, 0, tp],
                [
                    '$x12',
                    ['and', flags, 2],
                    [
                        progn,
                        ['call-void', "rt_w1d_ecc_mul", tc, pt, ['+', qp, 96], 0, tp],
                        ['call-void', "rt_w1d_ecc_mul", td, pz, ['+', qp, 64], 0, tp]
                    ],
                    [
                        progn,
                        ['call-void', "rt_w1d_ecc_mul", tc, pt, ['+', qp, 64], 0, tp],
                        ['call-void', "rt_w1d_ecc_add", td, pz, pz, 0]
                    ]
                ],
                ['call-void', "rt_w1d_ecc_sub", te, tb, ta, 0],
                ['call-void', "rt_w1d_ecc_add", th, tb, ta, 0],
                ['call-void', "rt_w1d_ecc_sub", tf, td, tc, 0],
                ['call-void', "rt_w1d_ecc_add", tg, td, tc, 0],
                ['call-void', "rt_w1d_ecc_cswap", tf, tg, 4, m],
                ['call-void', "rt_w1d_ecc_mul", px, te, tf, 0, tp],
                ['call-void', "rt_w1d_ecc_mul", py, tg, th, 0, tp],
                ['call-void', "rt_w1d_ecc_mul", pz, tf, tg, 0, tp],
                ['$x12', ['and', flags, 1], ['call-void', "rt_w1d_ecc_mul", pt, te, th, 0, tp]],
                [memset, st, 0, 384]
            ]
        ]
    ].

%% Constant-time safegcd scalar inversion mod P-256 group order N (op 14).
% local
xa_air_rt_w1d_ecc_inv() ->
    [[routine, "rt_w1d_ecc_inv_n", [['$x7', dp, ap]], '->', nil, [attrs, noguard], [
        'let*',
        [
            [st, ptr, [alloca, 400]],
            [fp, ptr, st],
            [gp, ptr, ['ptr+', st, 80]],
            [dv, ptr, ['ptr+', st, 160]],
            [ev, ptr, ['ptr+', st, 240]],
            [mp, ptr, ['ptr+', st, 320]],
            [src, ptr, ['i64->ptr', ap]],
            [dst, ptr, ['i64->ptr', dp]],
            ['$x2', mask, 67108863, delta, 1, k, 0]
        ],
        [memset, st, 0, 400],
        [
            '$x3',
            mp,
            0,
            6497617,
            8,
            41070783,
            16,
            32001851,
            24,
            45522014,
            32,
            62711546,
            40,
            mask,
            48,
            mask,
            56,
            1023,
            64,
            67043328,
            72,
            4194303
        ],
        [memcpy, fp, mp, 80],
        [store, i64, ev, 0, 1],
        [
            'let',
            [[j, i64, 0]],
            [
                while,
                ['<', j, 5],
                [
                    '$x9',
                    [w, [load, i64, src, [shl, j, 3]], o, [shl, j, 4]],
                    ['$x3', gp, o, ['and', w, mask], ['+', o, 8], ['$x21', w, 26, mask]]
                ],
                ['set!', j, ['+', j, 1]]
            ]
        ],
        [
            while,
            ['<', k, 23],
            [
                '$x9',
                [f0, [load, i64, fp, 0], g0, [load, i64, gp, 0], u, 1, v, 0, q, 0, r, 1, i, 0],
                [
                    while,
                    ['<', i, 26],
                    [
                        '$x8',
                        [
                            x,
                            ['and', [sar, ['-', 0, delta], 63], ['-', 0, ['and', g0, 1]]],
                            nf,
                            ['xor', f0, ['and', x, ['xor', f0, g0]]],
                            ng,
                            ['xor', g0, ['and', x, ['xor', g0, ['-', 0, f0]]]],
                            nu,
                            ['xor', u, ['and', x, ['xor', u, q]]],
                            nv,
                            ['xor', v, ['and', x, ['xor', v, r]]],
                            nq,
                            ['xor', q, ['and', x, ['xor', q, ['-', 0, u]]]],
                            nr,
                            ['xor', r, ['and', x, ['xor', r, ['-', 0, v]]]],
                            c,
                            ['-', 0, ['and', ng, 1]]
                        ],
                        [
                            '$x10',
                            delta,
                            ['+', ['xor', delta, ['and', x, ['xor', delta, ['-', 0, delta]]]], 2],
                            f0,
                            nf,
                            g0,
                            [sar, ['+', ng, ['and', nf, c]], 1],
                            u,
                            [shl, nu, 1],
                            v,
                            [shl, nv, 1],
                            q,
                            ['+', nq, ['and', nu, c]],
                            r,
                            ['+', nr, ['and', nv, c]]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    '$x8',
                    [
                        cf,
                        [sar, ['$x22', u, [load, i64, fp, 0], ['*', v, [load, i64, gp, 0]]], 26],
                        cg,
                        [sar, ['$x22', q, [load, i64, fp, 0], ['*', r, [load, i64, gp, 0]]], 26],
                        j,
                        0
                    ],
                    [
                        while,
                        ['<', j, 9],
                        [
                            '$x8',
                            [
                                o,
                                [shl, j, 3],
                                o1,
                                ['+', o, 8],
                                fj,
                                [load, i64, fp, o1],
                                gj,
                                [load, i64, gp, o1],
                                af,
                                ['$x40', ['*', u, fj], ['*', v, gj], cf],
                                ag,
                                ['$x40', ['*', q, fj], ['*', r, gj], cg]
                            ],
                            [store, i64, fp, o, ['and', af, mask]],
                            [store, i64, gp, o, ['and', ag, mask]],
                            ['$x10', cf, [sar, af, 26], cg, [sar, ag, 26]]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ],
                    [store, i64, fp, 72, cf],
                    [store, i64, gp, 72, cg]
                ],
                [
                    '$x8',
                    [
                        sd,
                        [sar, [load, i64, dv, 72], 63],
                        se,
                        [sar, [load, i64, ev, 72], 63],
                        d0,
                        [load, i64, dv, 0],
                        e0,
                        [load, i64, ev, 0],
                        md0,
                        ['+', ['and', u, sd], ['and', v, se]],
                        me0,
                        ['+', ['and', q, sd], ['and', r, se]],
                        ud0,
                        ['$x22', u, d0, ['*', v, e0]],
                        qd0,
                        ['$x22', q, d0, ['*', r, e0]],
                        md,
                        ['-', md0, ['and', ['$x22', 33506225, ['and', ud0, mask], md0], mask]],
                        me,
                        ['-', me0, ['and', ['$x22', 33506225, ['and', qd0, mask], me0], mask]],
                        cd,
                        [sar, ['+', ud0, ['*', md, 6497617]], 26],
                        ce,
                        [sar, ['+', qd0, ['*', me, 6497617]], 26],
                        j,
                        0
                    ],
                    [
                        while,
                        ['<', j, 9],
                        [
                            '$x8',
                            [
                                o,
                                [shl, j, 3],
                                o1,
                                ['+', o, 8],
                                dj,
                                [load, i64, dv, o1],
                                ej,
                                [load, i64, ev, o1],
                                mj,
                                [load, i64, mp, o1],
                                ad,
                                ['$x40', ['*', u, dj], ['*', v, ej], ['$x22', md, mj, cd]],
                                ae,
                                ['$x40', ['*', q, dj], ['*', r, ej], ['$x22', me, mj, ce]]
                            ],
                            [store, i64, dv, o, ['and', ad, mask]],
                            [store, i64, ev, o, ['and', ae, mask]],
                            ['$x10', cd, [sar, ad, 26], ce, [sar, ae, 26]]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ],
                    [store, i64, dv, 72, cd],
                    [store, i64, ev, 72, ce]
                ]
            ],
            ['set!', k, ['+', k, 1]]
        ],
        [
            '$x9',
            [sf, [sar, [load, i64, fp, 72], 63], pass, 0],
            [
                while,
                ['<', pass, 3],
                [
                    '$x9',
                    [m, [select, ['==', pass, 1], sf, [sar, [load, i64, dv, 72], 63]], c, 0, j, 0],
                    [
                        while,
                        ['<', j, 10],
                        [
                            '$x8',
                            [
                                o,
                                [shl, j, 3],
                                dj,
                                [load, i64, dv, o],
                                tv,
                                [
                                    '+',
                                    c,
                                    [select, ['==', pass, 1], ['-', ['xor', dj, m], m], ['+', dj, ['and', [load, i64, mp, o], m]]]
                                ]
                            ],
                            [store, i64, dv, o, [select, ['==', j, 9], tv, ['and', tv, mask]]],
                            ['set!', c, [sar, tv, 26]]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ]
                ],
                ['set!', pass, ['+', pass, 1]]
            ]
        ],
        [
            'let',
            [[j, i64, 0]],
            [
                while,
                ['<', j, 5],
                [
                    '$x9',
                    [o, [shl, j, 4]],
                    [store, i64, dst, [shl, j, 3], ['$x20', [load, i64, dv, o], [load, i64, dv, ['+', o, 8]], 26]]
                ],
                ['set!', j, ['+', j, 1]]
            ]
        ],
        [memset, st, 0, 400]
    ]]].

%% Public-data binary extended GCD mod P-256 order N (op 14, f = 0; verify only).
% local
xa_air_rt_w1d_ecc_inv_pub() ->
    [
        [
            routine,
            "rt_w1d_ecc_halve_n",
            [[p, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    x0,
                    [load, i64, p, 0],
                    x1,
                    [load, i64, p, 8],
                    x2,
                    [load, i64, p, 16],
                    x3,
                    [load, i64, p, 24],
                    odd,
                    ['and', x0, 1],
                    r0,
                    ['or', [shr, x0, 1], [shl, x1, 63]],
                    r1,
                    ['or', [shr, x1, 1], [shl, x2, 63]],
                    r2,
                    ['or', [shr, x2, 1], [shl, x3, 63]],
                    r3,
                    [shr, x3, 1]
                ],
                [
                    '$x12',
                    odd,
                    [
                        '$x8',
                        [
                            t0,
                            ['+', r0, ['or', [shl, 2044519777, 32], 2117178025]],
                            c0,
                            ['$x25', ['u<', t0, r0]],
                            t1a,
                            ['+', r1, ['or', [shl, 3732110678, 32], 3549155138]],
                            t1,
                            ['+', t1a, c0],
                            c1,
                            ['or', ['$x25', ['u<', t1a, r1]], ['$x25', ['u<', t1, c0]]],
                            t2a,
                            ['+', r2, [shr, -1, 1]],
                            t2,
                            ['+', t2a, c1],
                            c2,
                            ['or', ['$x25', ['u<', t2a, r2]], ['$x25', ['u<', t2, c1]]]
                        ],
                        [
                            '$x10',
                            r0,
                            t0,
                            r1,
                            t1,
                            r2,
                            t2,
                            r3,
                            ['+', ['+', r3, ['or', [shl, 2147483647, 32], 2147483648]], c2]
                        ]
                    ]
                ],
                ['$x3', p, 0, r0, 8, r1, 16, r2, 24, r3]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_sub_n",
            [[a, ptr], [b, ptr]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    a0,
                    [load, i64, a, 0],
                    a1,
                    [load, i64, a, 8],
                    a2,
                    [load, i64, a, 16],
                    a3,
                    [load, i64, a, 24],
                    b0,
                    [load, i64, b, 0],
                    b1,
                    [load, i64, b, 8],
                    b2,
                    [load, i64, b, 16],
                    b3,
                    [load, i64, b, 24],
                    e0,
                    ['$x25', ['u<', a0, b0]],
                    r0,
                    ['-', a0, b0],
                    r1a,
                    ['-', a1, b1],
                    e1,
                    ['or', ['$x25', ['u<', a1, b1]], ['$x25', ['u<', r1a, e0]]],
                    r1,
                    ['-', r1a, e0],
                    r2a,
                    ['-', a2, b2],
                    e2,
                    ['or', ['$x25', ['u<', a2, b2]], ['$x25', ['u<', r2a, e1]]],
                    r2,
                    ['-', r2a, e1],
                    r3a,
                    ['-', a3, b3],
                    e3,
                    ['or', ['$x25', ['u<', a3, b3]], ['$x25', ['u<', r3a, e2]]],
                    r3,
                    ['-', r3a, e2]
                ],
                [
                    '$x12',
                    e3,
                    [
                        '$x8',
                        [
                            t0,
                            ['+', r0, ['or', [shl, 4089039554, 32], 4234356049]],
                            c0,
                            ['$x25', ['u<', t0, r0]],
                            t1a,
                            ['+', r1, ['or', [shl, 3169254061, 32], 2803342980]],
                            t1,
                            ['+', t1a, c0],
                            c1,
                            ['or', ['$x25', ['u<', t1a, r1]], ['$x25', ['u<', t1, c0]]],
                            t2a,
                            ['+', r2, -1],
                            t2,
                            ['+', t2a, c1],
                            c2,
                            ['or', ['$x25', ['u<', t2a, r2]], ['$x25', ['u<', t2, c1]]]
                        ],
                        ['$x10', r0, t0, r1, t1, r2, t2, r3, ['+', ['+', r3, -4294967296], c2]]
                    ]
                ],
                ['$x3', a, 0, r0, 8, r1, 16, r2, 24, r3]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_inv_n_pub",
            [['$x7', dp, ap]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [xy, ptr, [alloca, 64]],
                    [xp, ptr, xy],
                    [yp, ptr, ['ptr+', xy, 32]],
                    [s, ptr, ['i64->ptr', ap]],
                    [dst, ptr, ['i64->ptr', dp]],
                    [
                        '$x2',
                        a0,
                        [load, i64, s, 0],
                        a1,
                        [load, i64, s, 8],
                        a2,
                        [load, i64, s, 16],
                        a3,
                        [load, i64, s, 24],
                        a4,
                        [load, i64, s, 32],
                        u0,
                        ['or', a0, [shl, a1, 52]],
                        u1,
                        ['or', [shr, a1, 12], [shl, a2, 40]],
                        u2,
                        ['or', [shr, a2, 24], [shl, a3, 28]],
                        u3,
                        ['or', [shr, a3, 36], [shl, a4, 16]],
                        v0,
                        ['or', [shl, 4089039554, 32], 4234356049],
                        v1,
                        ['or', [shl, 3169254061, 32], 2803342980],
                        v2,
                        -1,
                        v3,
                        -4294967296
                    ]
                ],
                [memset, xy, 0, 64],
                [store, i64, xp, 0, 1],
                [
                    '$x12',
                    ['or', u0, ['or', u1, ['or', u2, u3]]],
                    [
                        while,
                        [
                            'and',
                            [
                                'and',
                                ['!=', ['or', u0, ['or', u1, ['or', u2, u3]]], 0],
                                ['!=', ['or', v0, ['or', v1, ['or', v2, v3]]], 0]
                            ],
                            [
                                'and',
                                ['or', ['!=', u0, 1], ['!=', ['or', u1, ['or', u2, u3]], 0]],
                                ['or', ['!=', v0, 1], ['!=', ['or', v1, ['or', v2, v3]], 0]]
                            ]
                        ],
                        [
                            while,
                            ['and', ['==', ['and', u0, 1], 0], ['!=', ['or', u0, ['or', u1, ['or', u2, u3]]], 0]],
                            [
                                '$x10',
                                u0,
                                ['or', [shr, u0, 1], [shl, u1, 63]],
                                u1,
                                ['or', [shr, u1, 1], [shl, u2, 63]],
                                u2,
                                ['or', [shr, u2, 1], [shl, u3, 63]],
                                u3,
                                [shr, u3, 1]
                            ],
                            ['call-void', "rt_w1d_ecc_halve_n", xp]
                        ],
                        [
                            while,
                            ['and', ['==', ['and', v0, 1], 0], ['!=', ['or', v0, ['or', v1, ['or', v2, v3]]], 0]],
                            [
                                '$x10',
                                v0,
                                ['or', [shr, v0, 1], [shl, v1, 63]],
                                v1,
                                ['or', [shr, v1, 1], [shl, v2, 63]],
                                v2,
                                ['or', [shr, v2, 1], [shl, v3, 63]],
                                v3,
                                [shr, v3, 1]
                            ],
                            ['call-void', "rt_w1d_ecc_halve_n", yp]
                        ],
                        [
                            '$x9',
                            [
                                ge,
                                [
                                    select,
                                    ['!=', u3, v3],
                                    ['$x25', ['u>', u3, v3]],
                                    [
                                        select,
                                        ['!=', u2, v2],
                                        ['$x25', ['u>', u2, v2]],
                                        [select, ['!=', u1, v1], ['$x25', ['u>', u1, v1]], ['$x25', ['u>=', u0, v0]]]
                                    ]
                                ]
                            ],
                            [
                                '$x12',
                                ge,
                                [
                                    '$x8',
                                    [
                                        b0,
                                        ['$x25', ['u<', u0, v0]],
                                        d0,
                                        ['-', u0, v0],
                                        d1a,
                                        ['-', u1, v1],
                                        b1,
                                        ['or', ['$x25', ['u<', u1, v1]], ['$x25', ['u<', d1a, b0]]],
                                        d1,
                                        ['-', d1a, b0],
                                        d2a,
                                        ['-', u2, v2],
                                        b2,
                                        ['or', ['$x25', ['u<', u2, v2]], ['$x25', ['u<', d2a, b1]]],
                                        d2,
                                        ['-', d2a, b1]
                                    ],
                                    ['$x10', u0, d0, u1, d1, u2, d2, u3, ['-', ['-', u3, v3], b2]],
                                    ['call-void', "rt_w1d_ecc_sub_n", xp, yp]
                                ],
                                [
                                    '$x8',
                                    [
                                        b0,
                                        ['$x25', ['u<', v0, u0]],
                                        d0,
                                        ['-', v0, u0],
                                        d1a,
                                        ['-', v1, u1],
                                        b1,
                                        ['or', ['$x25', ['u<', v1, u1]], ['$x25', ['u<', d1a, b0]]],
                                        d1,
                                        ['-', d1a, b0],
                                        d2a,
                                        ['-', v2, u2],
                                        b2,
                                        ['or', ['$x25', ['u<', v2, u2]], ['$x25', ['u<', d2a, b1]]],
                                        d2,
                                        ['-', d2a, b1]
                                    ],
                                    ['$x10', v0, d0, v1, d1, v2, d2, v3, ['-', ['-', v3, u3], b2]],
                                    ['call-void', "rt_w1d_ecc_sub_n", yp, xp]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [rp, ptr, [select, ['and', ['==', u0, 1], ['==', ['or', u1, ['or', u2, u3]], 0]], xp, yp]],
                        [
                            '$x2',
                            r0,
                            [load, i64, rp, 0],
                            r1,
                            [load, i64, rp, 8],
                            r2,
                            [load, i64, rp, 16],
                            r3,
                            [load, i64, rp, 24],
                            m52,
                            4503599627370495
                        ]
                    ],
                    [
                        '$x3',
                        dst,
                        0,
                        ['and', r0, m52],
                        8,
                        ['and', ['or', [shr, r0, 52], [shl, r1, 12]], m52],
                        16,
                        ['and', ['or', [shr, r1, 40], [shl, r2, 24]], m52],
                        24,
                        ['and', ['or', [shr, r2, 28], [shl, r3, 36]], m52],
                        32,
                        [shr, r3, 16]
                    ]
                ]
            ]
        ]
    ].

%% Public-data P-256 and Ed25519 double-scalar Straus loops (op 15).
% local
xa_air_rt_w1d_ecc_straus() ->
    [
        [
            routine,
            "rt_w1d_ecc_wnaf52",
            [[out, ptr], [lp, ptr], [w, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [
                    l0,
                    [load, i64, lp, 0],
                    l1,
                    [load, i64, lp, 8],
                    l2,
                    [load, i64, lp, 16],
                    l3,
                    [load, i64, lp, 24],
                    l4,
                    [load, i64, lp, 32],
                    m52,
                    4503599627370495,
                    full,
                    [shl, 1, w],
                    half,
                    [shl, 1, ['-', w, 1]],
                    mask,
                    ['-', [shl, 1, w], 1],
                    i,
                    0
                ],
                [memset, out, 0, 2064],
                [
                    while,
                    ['and', ['<=', i, 256], ['!=', ['or', ['or', l0, l1], ['or', l2, ['or', l3, l4]]], 0]],
                    [
                        '$x12',
                        ['and', l0, 1],
                        [
                            '$x9',
                            [u, ['and', l0, mask]],
                            [
                                'if',
                                ['>=', u, half],
                                [
                                    '$x8',
                                    [
                                        t0,
                                        ['+', l0, ['-', full, u]],
                                        c0,
                                        [shr, t0, 52],
                                        t1,
                                        ['+', l1, c0],
                                        c1,
                                        [shr, t1, 52],
                                        t2,
                                        ['+', l2, c1],
                                        c2,
                                        [shr, t2, 52],
                                        t3,
                                        ['+', l3, c2],
                                        c3,
                                        [shr, t3, 52]
                                    ],
                                    [store, i64, out, [shl, i, 3], ['-', u, full]],
                                    ['$x10', l0, ['and', t0, m52], l1, ['and', t1, m52], l2, ['and', t2, m52], l3, ['and', t3, m52]],
                                    ['$x23', l4, c3]
                                ],
                                [progn, [store, i64, out, [shl, i, 3], u], ['$x24', l0, u]]
                            ]
                        ]
                    ],
                    [
                        '$x10',
                        l0,
                        ['$x20', [shr, l0, 1], ['and', l1, 1], 51],
                        l1,
                        ['$x20', [shr, l1, 1], ['and', l2, 1], 51],
                        l2,
                        ['$x20', [shr, l2, 1], ['and', l3, 1], 51],
                        l3,
                        ['$x20', [shr, l3, 1], ['and', l4, 1], 51],
                        l4,
                        [shr, l4, 1]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_p256_set",
            [['$x7', sb, qp, neg, z0, hw]],
            '->',
            nil,
            [attrs, noguard],
            [memcpy, ['i64->ptr', sb], ['i64->ptr', qp], 64],
            [
                'if',
                ['!=', neg, 0],
                [
                    'if',
                    ['!=', hw, 0],
                    ['call-void', "rt_p256_sub_hw", ['+', sb, 32], z0, ['+', sb, 32]],
                    ['call-void', "rt_w1d_ecc_sub", ['+', sb, 32], z0, ['+', sb, 32], 1]
                ]
            ],
            [memcpy, ['i64->ptr', ['+', sb, 64]], ['i64->ptr', ['+', sb, 672]], 32]
        ],
        [
            routine,
            "rt_w1d_ecc_p256_straus",
            [['$x7', sb, gp, u2p, u1p, hw]],
            '->',
            nil,
            [
                'let*',
                [
                    [wq, ptr, [alloca, 2064]],
                    [wg, ptr, [alloca, 2064]],
                    [z0, ptr, [alloca, 32]],
                    ['$x2', z0i, ['ptr->i64', z0], stf, ['+', sb, 320], inf, 1, drun, 0, i, 256]
                ],
                ['call-void', "rt_w1d_ecc_wnaf52", wq, ['i64->ptr', u2p], 5],
                ['call-void', "rt_w1d_ecc_wnaf52", wg, ['i64->ptr', u1p], 8],
                [memset, z0, 0, 32],
                [
                    while,
                    ['>=', i, 0],
                    [
                        '$x9',
                        [dq, [load, i64, wq, [shl, i, 3]], dg, [load, i64, wg, [shl, i, 3]]],
                        [
                            'if',
                            ['and', ['==', dq, 0], ['==', dg, 0]],
                            ['$x13', inf, ['$x23', drun, 1]],
                            [
                                progn,
                                [
                                    '$x13',
                                    inf,
                                    [
                                        '$x9',
                                        [dn, ['+', drun, 1]],
                                        [
                                            'if',
                                            ['!=', hw, 0],
                                            ['call-void', "rt_p256_dbl_hw", sb, dn],
                                            ['call-void', "rt_w1d_ecc_p256_dbl_sw", sb, dn]
                                        ]
                                    ]
                                ],
                                ['set!', drun, 0],
                                [
                                    '$x12',
                                    dq,
                                    [
                                        '$x8',
                                        [
                                            neg,
                                            [select, ['<', dq, 0], 1, 0],
                                            idx,
                                            ['$x21', [select, ['<', dq, 0], ['-', 0, dq], dq], 1, 7],
                                            qp,
                                            ['+', sb, [shl, ['+', 100, ['*', 12, idx]], 3]]
                                        ],
                                        [
                                            '$x12',
                                            inf,
                                            [progn, ['call-void', "rt_w1d_ecc_p256_set", sb, qp, neg, z0i, hw], ['set!', inf, 0]],
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    ['!=', hw, 0],
                                                    ['call-void', "rt_p256_madd_hw", sb, qp, neg, stf],
                                                    ['call-void', "rt_w1d_ecc_p256_madd_sw", sb, qp, neg, stf]
                                                ],
                                                [
                                                    '$x9',
                                                    [s, ['$x6', stf, 0]],
                                                    [
                                                        '$x12',
                                                        ['and', s, 1],
                                                        [
                                                            'if',
                                                            ['==', s, 3],
                                                            [
                                                                progn,
                                                                ['call-void', "rt_w1d_ecc_p256_set", sb, qp, neg, z0i, hw],
                                                                [
                                                                    'if',
                                                                    ['!=', hw, 0],
                                                                    ['call-void', "rt_p256_dbl_hw", sb, 1],
                                                                    ['call-void', "rt_w1d_ecc_p256_dbl_sw", sb, 1]
                                                                ]
                                                            ],
                                                            ['set!', inf, 1]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    '$x12',
                                    dg,
                                    [
                                        '$x8',
                                        [
                                            neg,
                                            [select, ['<', dg, 0], 1, 0],
                                            idx,
                                            ['$x21', [select, ['<', dg, 0], ['-', 0, dg], dg], 1, 63],
                                            qp,
                                            ['+', gp, [shl, idx, 6]]
                                        ],
                                        [
                                            '$x12',
                                            inf,
                                            [progn, ['call-void', "rt_w1d_ecc_p256_set", sb, qp, neg, z0i, hw], ['set!', inf, 0]],
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    ['!=', hw, 0],
                                                    ['call-void', "rt_p256_madd_hw", sb, qp, neg, stf],
                                                    ['call-void', "rt_w1d_ecc_p256_madd_sw", sb, qp, neg, stf]
                                                ],
                                                [
                                                    '$x9',
                                                    [s, ['$x6', stf, 0]],
                                                    [
                                                        '$x12',
                                                        ['and', s, 1],
                                                        [
                                                            'if',
                                                            ['==', s, 3],
                                                            [
                                                                progn,
                                                                ['call-void', "rt_w1d_ecc_p256_set", sb, qp, neg, z0i, hw],
                                                                [
                                                                    'if',
                                                                    ['!=', hw, 0],
                                                                    ['call-void', "rt_p256_dbl_hw", sb, 1],
                                                                    ['call-void', "rt_w1d_ecc_p256_dbl_sw", sb, 1]
                                                                ]
                                                            ],
                                                            ['set!', inf, 1]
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
                    ['set!', i, ['-', i, 1]]
                ],
                [
                    'if',
                    ['and', ['==', inf, 0], ['>', drun, 0]],
                    [
                        'if',
                        ['!=', hw, 0],
                        ['call-void', "rt_p256_dbl_hw", sb, drun],
                        ['call-void', "rt_w1d_ecc_p256_dbl_sw", sb, drun]
                    ]
                ],
                [store, i64, ['i64->ptr', sb], 2024, inf]
            ]
        ],
        [
            routine,
            "rt_w1d_ecc_ed_straus",
            [['$x7', sb, bp, nsp, nkp, hw]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[ns, ptr, ['i64->ptr', nsp]], [nk, ptr, ['i64->ptr', nkp]], ['$x2', first, 1, drun, 0, i, 255]],
                [
                    while,
                    ['>=', i, 0],
                    [
                        '$x9',
                        [ds, [load, i64, ns, [shl, i, 3]], dk, [load, i64, nk, [shl, i, 3]]],
                        [
                            'if',
                            ['and', ['==', ds, 0], ['==', dk, 0]],
                            ['$x13', first, ['$x23', drun, 1]],
                            [
                                progn,
                                [
                                    '$x13',
                                    first,
                                    [
                                        '$x9',
                                        [dn, ['+', drun, 1]],
                                        [
                                            'if',
                                            ['!=', hw, 0],
                                            ['call-void', "rt_fe25519_ed_dbl_hw", sb, dn, 1],
                                            ['call-void', "rt_w1d_ecc_ed_dbl_sw", sb, dn, 1]
                                        ]
                                    ]
                                ],
                                ['$x10', first, 0, drun, 0],
                                [
                                    '$x12',
                                    ds,
                                    [
                                        '$x8',
                                        [
                                            neg,
                                            [select, ['<', ds, 0], 1, 0],
                                            idx,
                                            ['$x21', [select, ['<', ds, 0], ['-', 0, ds], ds], 1, 31],
                                            qp,
                                            ['+', bp, ['*', idx, 96]]
                                        ],
                                        [
                                            'if',
                                            ['!=', hw, 0],
                                            ['call-void', "rt_fe25519_ed_add_hw", sb, qp, neg, 1],
                                            ['call-void', "rt_w1d_ecc_ed_add_sw", sb, qp, neg, 1]
                                        ]
                                    ]
                                ],
                                [
                                    '$x12',
                                    dk,
                                    [
                                        '$x8',
                                        [
                                            neg,
                                            [select, ['<', dk, 0], 1, 0],
                                            idx,
                                            ['$x21', [select, ['<', dk, 0], ['-', 0, dk], dk], 1, 7],
                                            qp,
                                            ['+', sb, [shl, ['+', 120, [shl, idx, 4]], 3]]
                                        ],
                                        [
                                            'if',
                                            ['!=', hw, 0],
                                            ['call-void', "rt_fe25519_ed_add_hw", sb, qp, neg, 2],
                                            ['call-void', "rt_w1d_ecc_ed_add_sw", sb, qp, neg, 2]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['set!', i, ['-', i, 1]]
                ],
                [
                    'if',
                    ['and', ['==', first, 0], ['>', drun, 0]],
                    [
                        'if',
                        ['!=', hw, 0],
                        ['call-void', "rt_fe25519_ed_dbl_hw", sb, drun, 0],
                        ['call-void', "rt_w1d_ecc_ed_dbl_sw", sb, drun, 0]
                    ]
                ]
            ]
        ]
    ].

%% Raw compact 256-bit field VM routine list.
% local
xa_air_rt_w1d_ecc_raw() ->
    xa_append_fast(
        xa_air_rt_w1d_ecc_arith_lo(),
        xa_append_fast(
            xa_air_rt_w1d_ecc_arith_hi(),
            xa_append_fast(
                xa_air_rt_w1d_ecc_moves(),
                xa_append_fast(
                    xa_air_rt_w1d_ecc_vm_ops(),
                    xa_append_fast(
                        xa_air_rt_w1d_ecc_pt_sw(),
                        xa_append_fast(
                            xa_air_rt_w1d_ecc_inv(),
                            xa_append_fast(xa_air_rt_w1d_ecc_inv_pub(), xa_air_rt_w1d_ecc_straus())
                        )
                    )
                )
            )
        )
    ).

%% Core 256-bit field VM routine list merged into `xa-air-rt-w1d-aead-routines` (eagerly expanded).
xa_air_rt_w1d_ecc_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w1d_ecc_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Take the first `n` items of `xs` for HW leaf stub parameter lists (Stage-0 safe, zero `sym`).
% local
xa_air_rt_w1d_stub_take(N, Xs, Acc) ->
    case ((N =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_w1d_stub_take((N - 1), al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Build HW leaf stub routines from `(name arity ret a64-hw-p apple-hw-p)` table for `mode` (`'nonx64`, `'a64`, `'apple`).
% local
xa_air_rt_w1d_aead_stubs_loop(Specs, Mode, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sp = al_car(Specs),
            Nm = al_nth(0, Sp),
            Rv = case ((Mode =:= apple) andalso (Nm =:= "rt_aead_hw_probe")) of
                true -> 67;
                false -> al_nth(2, Sp)
            end,
            HwP = case (Mode =:= a64) of
                true -> al_nth(3, Sp);
                false -> case (Mode =:= apple) of
                    true -> al_nth(4, Sp);
                    false -> nil
                end
            end,
            Attrs = case al_truthy(HwP) of
                true -> [attrs, noguard, 'no-tc', noinline, 'a64-aead-hw'];
                false -> [attrs, noguard, 'no-tc']
            end,
            xa_air_rt_w1d_aead_stubs_loop(
                al_cdr(Specs),
                Mode,
                al_cons([
                    routine,
                    Nm,
                    xa_air_rt_w1d_stub_take(
                        al_nth(1, Sp),
                        [[a0, i64], [a1, i64], [a2, i64], [a3, i64], [a4, i64], [a5, i64]],
                        nil
                    ),
                    '->',
                    [i64],
                    Attrs,
                    [ret, Rv]
                ], Acc)
            )
    end.

%% Parameterized HW leaf stubs for `mode` (`'nonx64` portable, `'a64` Linux/Android AArch64, `'apple` Apple arm64).
xa_air_rt_w1d_aead_stubs_for(Mode) ->
    xa_append_fast(
        xa_append_fast(xa_air_rt_w1d_simd_x64_stubs(), xa_air_rt_w1d_aes_blk_stubs((not (Mode =:= nonx64)))),
        xa_air_rt_w1d_aead_stubs_loop(
            [
                ["rt_sha512_hw_probe", 1, 1, true, nil],
                ["rt_sha512_blocks_hw", 4, 0, true, nil],
                ["rt_aead_hw_probe", 1, 1, true, nil],
                ["rt_aead_aes128_ecb_hw", 1, 0, true, true],
                ["rt_aead_aes128_gcm_hw", 1, 0, true, true],
                ["rt_aead_aes256_gcm_hw", 1, 0, true, true],
                ["rt_aead_chacha20_avx2", 1, 0, true, true],
                ["rt_pqc_hw_probe", 1, 1, true, nil],
                ["rt_keccak4x_hw", 2, 0, nil, nil],
                ["rt_keccak1x_hw", 2, 0, true, nil],
                ["rt_ntt_avx2", 4, 0, true, nil],
                ["rt_pqmul_avx2", 6, 0, true, nil],
                ["rt_ecc_hw_probe", 1, 1, nil, nil],
                ["rt_fe25519_mul_hw", 3, 0, nil, nil],
                ["rt_fe25519_sq_hw", 3, 0, nil, nil],
                ["rt_p256_mont_mul_hw", 3, 0, nil, nil],
                ["rt_p256_mont_sq_hw", 3, 0, nil, nil],
                ["rt_fe25519_add_hw", 3, 0, nil, nil],
                ["rt_fe25519_sub_hw", 3, 0, nil, nil],
                ["rt_p256_add_hw", 3, 0, nil, nil],
                ["rt_p256_sub_hw", 3, 0, nil, nil],
                ["rt_p256_dbl_hw", 2, 0, nil, nil],
                ["rt_p256_madd_hw", 4, 0, nil, nil],
                ["rt_fe25519_ed_dbl_hw", 3, 0, nil, nil],
                ["rt_fe25519_ed_add_hw", 4, 0, nil, nil],
                ["rt_ecc_lookup_hw", 5, 0, nil, nil]
            ],
            Mode,
            nil
        )
    ).

%% Portable stubs for the 26 x86-64 HW leaf labels on targets without hand-written leaves (WASM, Windows).
xa_air_rt_w1d_aead_nonx64_stubs() ->
    xa_air_rt_w1d_aead_stubs_for(nonx64).

%% Linux/Android AArch64 HW leaf stubs (`a64-aead-hw` marks leaves replaced by `xa_comp_aead_a64.aln`).
xa_air_rt_w1d_aead_a64_stubs() ->
    xa_air_rt_w1d_aead_stubs_for(a64).

%% Complete AEAD routine list merged into `xa-air-rt-w1d-routines`.
%% Raw compact AEAD/Keccak/PQ-NTT/SHA-512/ECC routine bundle.
% local
xa_air_rt_w1d_aead_raw() ->
    xa_append_fast(
        xa_air_rt_w1d_aead_aes_sw(),
        xa_append_fast(
            xa_air_rt_w1d_aead_ghash_sw(),
            xa_append_fast(
                xa_air_rt_w1d_aead_gcm_sw(),
                xa_append_fast(
                    xa_air_rt_w1d_aead_chacha_sw(),
                    xa_append_fast(
                        xa_air_rt_w1d_aead_poly1305(),
                        xa_append_fast(
                            xa_air_rt_w1d_aead_aes_dispatch(),
                            xa_append_fast(
                                xa_air_rt_w1d_aead_aes_builtins(),
                                xa_append_fast(
                                    xa_air_rt_w1d_aead_cc_builtins(),
                                    xa_append_fast(
                                        xa_air_rt_w1d_keccak_raw(),
                                        xa_append_fast(
                                            xa_air_rt_w1d_pq_ntt_raw(),
                                            xa_append_fast(xa_air_rt_w1d_sha512_raw(), xa_air_rt_w1d_ecc_raw())
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    ).

%% Public export returning AEAD/Keccak/PQ-NTT/SHA-512/ECC routines (eagerly expanded).
xa_air_rt_w1d_aead_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w1d_aead_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Lazy AEAD/Keccak/PQ-NTT/SHA-512/ECC routines expanded on demand only when reachable.
xa_air_rt_w1d_aead_routines_lazy() ->
    xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_aead_raw(), w2p, nil, nil).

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

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

