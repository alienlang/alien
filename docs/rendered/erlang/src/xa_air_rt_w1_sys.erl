% [Alien pure view (erlang) | 32 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1s_delim_code/1, xa_air_rt_w1s_delim_bytes_rev/2, xa_air_rt_w1s_data/0, xa_air_rt_w1s_hof_routines/0, xa_air_rt_w1s_proc_routines/0, xa_air_rt_w1s_cli_routines/0, xa_air_rt_w1s_entropy_routines/0, xa_air_rt_w1s_routines/0, xa_air_rt_w1s_routines_lazy/0]).

%% Classifies an ASCII byte as S-expression whitespace (2), delimiter (1), or atom byte (0).
xa_air_rt_w1s_delim_code(B) ->
    case ((B == 32) orelse (B == 9) orelse (B == 10) orelse (B == 13)) of
        true -> 2;
        false -> case ((B == 40) orelse
            (B == 41) orelse
            (B == 59) orelse
            (B == 34) orelse
            (B == 39) orelse
            (B == 44) orelse
            (B == 96)) of
            true -> 1;
            false -> 0
        end
    end.

%% Builds the 256-byte parse-lisp delimiter classification LUT (rt_d_w1s_pl_delim) from 255 down to 0.
xa_air_rt_w1s_delim_bytes_rev(B, Acc) ->
    case (B < 0) of
        true -> Acc;
        false -> xa_air_rt_w1s_delim_bytes_rev((B - 1), al_cons(xa_air_rt_w1s_delim_code(B), Acc))
    end.

%% Public export returning Wave 1 System static (data ...) forms: reader delimiter table,
%% parser/formatter keyword strings, and arena/apply/OS/exec error messages.
xa_air_rt_w1s_data() ->
    al_cons([data, "rt_d_w1s_pl_delim", "raw", xa_air_rt_w1s_delim_bytes_rev(255, nil)], xa_air_rt_unpack_sdata(
    "w1s_arena_depth@with-arena nesting depth exceeded~w1s_ap_pre@Arity mismatch: apply of ~w1s_ap_post@ with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n~w1s_io@File I/O error\n~w1s_sb_mmap@mmap-file not allowed in sandbox~w1s_mmf_notreg@mmap-file: not a regular file\n~w1s_rf_toolarge@read-file: input exceeds 67108864-byte limit~w1s_sb_mem@Sandbox memory limit exceeded~w1s_sexec_pre@sys-exec: cannot execute '~w1s_pspawn_pre@proc-spawn: cannot execute '~w1s_rl_toolarge@read-line exceeded 16 MiB limit\n~w1s_proc_handle@proc: invalid or closed handle\n~w1s_proc_full@proc-spawn: process table full\n~w1s_argv_big@sys-exec/proc-spawn: argv exceeds 1048576 entries\n~w1s_argv_bytes@sys-exec/proc-spawn: argv exceeds 16777216 bytes\n~w1s_sexec_post@' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)~w1s_sexec_post2@'~w1s_usrbin@/usr/bin/~w1s_bin@/bin/~w1s_usrlocbin@/usr/local/bin/~w1s_quote@quote~w1s_qq@quasiquote~w1s_unq@unquote~w1s_unqs@unquote-splicing~w1s_dot@.~w1s_veclit@__xa_vec_lit~w1s_pl_ubar@Unterminated |symbol|~w1s_pl_ustr@Unterminated string literal~w1s_pl_unexp@Unexpected ')'~w1s_pl_dang@Dangling quote before ')'~w1s_pl_uncl@Unclosed '(' or '#(' or dangling quote~w1s_pl_vdot@Dotted pair syntax not allowed inside vector literal~w1s_cli_args@invalid --args: expected exactly one proper list~w1s_fp_sp8@        ~w1s_fp_nl@\n~w1s_fp_nl2@\n\n~w1s_fp_defun_p@defun ~w1s_fp_let_p@let (~w1s_fp_if_p@if ~w1s_fp_while_p@while ~w1s_fp_empty_p@()~w1s_defun_k@defun~w1s_let_k@let~w1s_if_k@if~w1s_list_k@list~w1s_catch_k@catch-return~w1s_while_k@while~w1s_progn_k@progn~w1s_and_k@and~w1s_or_k@or~w1s_turn_h1@===TURN ~w1s_turn_h2@===\n~w1s_turn_e1@\n===END_TURN ~w1s_ok_pfx@OK ~w1s_bad_call@Unknown exported function~w1s_dmn_pfx@xa-daemon-prefix~w1s_dmn_comp@xa-daemon-compile~w1s_vcf_err@error: ~w1s_vcf_unk@unknown option '~w1s_vcf_unk2@'\nusage: <program> [--call <fn>] [--args '(<arg> ...)'] [--gc-size <bytes>] [--bench <n>] [--gc-stats] [--profile] [-- <user args>]\n~w1s_vcf_miss@missing value for '~w1s_vcf_miss2@'\n~w1s_vcf_inv@invalid value '~w1s_vcf_inv2@' for '~w1s_vcf_invgc@': expected a decimal integer from 0 to 4294967296 (sizes below 65536 use the 65536-byte minimum)\n~w1s_vcf_invb@': expected a decimal integer from 0 to 4294967295\n~w1s_vcf_invs@': expected a decimal integer from 0 to 1099511627776 (sizes below 65536 use the 65536-byte minimum)\n~w1s_vcf_invint@': expected an optional sign followed by decimal digits (e.g. -42)\n~w1s_fl_dd@--~w1s_fl_gcsz@--gc-size~w1s_fl_gcth@--gc-thresh~w1s_fl_s@-s~w1s_fl_bench@--bench~w1s_fl_intarg@--int-arg~w1s_fl_outelf@--out-elf~w1s_fl_outhex@--out-elf-hex~w1s_fl_call@--call~w1s_val_flags@--call --arg --args --file-arg --file-arg2 --aln-file-arg --aln-manifest --out --out-elf --out-elf-hex --jit-aln --repl-init --repl-step --repl-reply --turn-sep --script-file~w1s_bool_flags@--raw --format-program --gc-stats --profile --profile-json --sandbox-worker --compile-daemon --no-typecheck --strict-types~w1s_env_syncexit@ALIEN_SYNC_EXIT=~w1s_env_noprefault@ALIEN_NO_PREFAULT=",
    nil
)).

%% Part 1 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 6 routines.
% local
xa_air_rt_w1s_hof_routines_part_01() ->
    [
        [
            routine,
            "rt_alloc_clo",
            [['$x7', fn_ptr, arity, nenv], [self_val, val]],
            val,
            ['$x16', ['u>', nenv, 67108859], "rt_w1s_alloc_clo_slow", fn_ptr, arity, nenv, self_val],
            [
                '$x8',
                [totb, ['+', 40, [shl, nenv, 3]], p, ['hp-get'], nxt, ['+', p, totb]],
                [
                    '$x16',
                    ['or', ['u<', nxt, p], ['u>', nxt, ['hl-get']]],
                    "rt_w1s_alloc_clo_slow",
                    fn_ptr,
                    arity,
                    nenv,
                    self_val
                ],
                ['hp-set', nxt],
                [
                    'let',
                    [[pp, ptr, ['i64->ptr', p]]],
                    ['$x3', pp, 0, ['or', [shl, totb, 8], 32], 8, fn_ptr, 16, arity, 24, nenv],
                    [store, val, pp, 32, self_val],
                    [
                        'let',
                        [[i, i64, 0]],
                        [while, ['<', i, nenv], [storex, val, pp, i, 8, 40, [nil]], ['set!', i, ['+', i, 1]]]
                    ],
                    [ret, ['i64->val', ['or', p, 4]]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_alloc_clo_slow",
            [['$x7', fn_ptr, arity, nenv], [self_val, val]],
            '->',
            [val],
            [
                'if',
                ['or', ['<', nenv, 0], ['>', nenv, 67108864]],
                [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
            ],
            [
                'let*',
                [['$x2', totb, ['+', 40, ['*', nenv, 8]], p, [call, "rt_alloc", totb]], [pp, ptr, ['i64->ptr', p]]],
                ['$x3', pp, 0, ['or', [shl, totb, 8], 32], 8, fn_ptr, 16, arity, 24, nenv],
                [store, val, pp, 32, self_val],
                [
                    'let',
                    [[i, i64, 0]],
                    [while, ['<', i, nenv], [storex, val, pp, i, 8, 40, [nil]], ['set!', i, ['+', i, 1]]]
                ],
                [ret, ['i64->val', ['or', p, 4]]]
            ]
        ],
        [
            routine,
            "rt_w1s_err_arity_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_arity"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_b_funcall",
            [[argc, i64], [argv, ptr]],
            val,
            ['$x16', ['<', argc, 1], "rt_w1s_err_arity_val"],
            [
                'let',
                [[clo, val, [load, val, argv, 0]]],
                [tailcall, "rt_call_clo", clo, ['-', argc, 1], ['+', ['ptr->i64', argv], 8]]
            ]
        ],
        [
            routine,
            "rt_b_apply",
            [[argc, i64], [argv, ptr]],
            val,
            ['$x16', ['<', argc, 2], "rt_w1s_err_arity_val"],
            [
                'let*',
                [
                    [av, i64, ['ptr->i64', argv]],
                    [clo, val, [load, val, ['i64->ptr', av], 0]],
                    [tail, val, [loadx, val, ['i64->ptr', av], ['-', argc, 1], 8, 0]]
                ],
                [tailcall, "rt_w1s_apply", clo, tail, ['-', argc, 2], ['+', av, 8], 1]
            ]
        ],
        [
            routine,
            "rt_w1s_large_apply_kind",
            [[clo, val]],
            i64,
            [
                'let',
                [[cw, i64, ['val->i64', clo]]],
                ['$x11', ['!=', ['and', cw, 7], 4], ['call-void', "rt_err_notfn"], [ret, 0]],
                [
                    '$x9',
                    [entry, ['$x6', ['-', cw, 4], 8]],
                    ['if', ['==', entry, ['sym-addr', "rt_b_add"]], [ret, 1]],
                    ['if', ['==', entry, ['sym-addr', "rt_b_mul"]], [ret, 2]],
                    ['if', ['==', entry, ['sym-addr', "rt_b_list"]], [ret, 3]],
                    ['if', ['==', entry, ['sym-addr', "rt_b_vec"]], [ret, 4]],
                    ['if', ['==', entry, ['sym-addr', "rt_b_append"]], [ret, 5]],
                    ['if', ['==', entry, ['sym-addr', "rt_b_string_append"]], [ret, 6]],
                    [
                        'let*',
                        [
                            [nm, val, [call, "rt_clo_name", clo]],
                            [m1, val, [call, "rt_str_append2", [data, "rt_d_w1s_ap_pre"], nm]]
                        ],
                        ['call-void', "rt_fatal_str", [call, "rt_str_append2", m1, [data, "rt_d_w1s_ap_post"]]]
                    ],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_apply",
            [[clo, val], [tail, val], ['$x7', npfx, prefix, tick_p]],
            val,
            [
                'let',
                [[cw, i64, ['val->i64', clo]]],
                [
                    'if',
                    ['and', ['!=', ['tc-load', sandbox], 2], ['==', ['and', cw, 7], 4], ['u<=', npfx, 16]],
                    [
                        '$x9',
                        [arity, ['$x6', ['-', cw, 4], 16]],
                        [
                            'if',
                            ['and', ['>=', arity, 0], ['<=', arity, 16], ['<=', npfx, arity]],
                            [
                                'let*',
                                [
                                    [buf_i, i64, ['+', ['tc-load', base], 69800]],
                                    [buf, ptr, ['i64->ptr', buf_i]],
                                    ['$x2', i, 0, cur, ['val->i64', tail]]
                                ],
                                [
                                    while,
                                    ['<', i, npfx],
                                    [storex, val, buf, i, 8, 0, [loadx, val, ['i64->ptr', prefix], i, 8, 0]],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                [
                                    while,
                                    ['and', ['==', ['and', cur, 7], 1], ['<', i, arity]],
                                    [storex, i64, buf, i, 8, 0, ['$x6', cur, 7]],
                                    ['set!', cur, [load, i64, ['i64->ptr', cur], 15]],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                ['$x16', ['and', ['==', cur, 7], ['==', i, arity]], "rt_call_clo", clo, arity, buf_i]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_w1s_apply_slow", clo, tail, npfx, prefix, tick_p]
        ]
    ].

%% Part 2 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 5 routines.
% local
xa_air_rt_w1s_hof_routines_part_02() ->
    [
        [
            routine,
            "rt_w1s_apply_slow",
            [[clo, val], [tail, val], ['$x7', npfx, prefix, tick_p]],
            '->',
            [val],
            [
                'let',
                [
                    [cnt, i64, npfx],
                    [cur, val, tail],
                    [kind, i64, 0],
                    [do_tick, b1, ['and', ['!=', tick_p, 0], ['==', ['tc-load', sandbox], 2]]]
                ],
                ['$x15', ['u>', cnt, 1030], kind, [call, "rt_w1s_large_apply_kind", clo]],
                [
                    'if',
                    ['and', ['not', do_tick], ['u<=', cnt, 1030]],
                    [
                        '$x9',
                        [c, ['val->i64', cur]],
                        [
                            while,
                            ['and', ['==', ['and', c, 7], 1], ['<', cnt, 1030]],
                            ['set!', cnt, ['+', cnt, 1]],
                            ['set!', c, [load, i64, ['i64->ptr', c], 15]]
                        ],
                        ['set!', cur, ['i64->val', c]]
                    ]
                ],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    ['if', do_tick, ['call-void', "rt_w1s_sb_tick"]],
                    ['set!', cnt, ['+', cnt, 1]],
                    ['$x15', ['==', cnt, 1031], kind, [call, "rt_w1s_large_apply_kind", clo]],
                    ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                ],
                [
                    '$x11',
                    ['!=', ['val->i64', cur], 7],
                    ['call-void', "rt_err_expects", [data, "rt_d_ef_aplist"], ['val->i64', cur]],
                    [ret, [nil]]
                ],
                ['if', ['u>', cnt, 33554432], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let',
                    [[cw, i64, ['val->i64', clo]]],
                    [
                        'if',
                        ['and', ['==', ['and', cw, 7], 4], ['<=', cnt, 16]],
                        [
                            '$x9',
                            [arity, ['$x6', ['-', cw, 4], 16]],
                            [
                                'if',
                                ['and', ['>=', arity, 0], ['==', arity, cnt]],
                                [
                                    'let*',
                                    [[buf_i, i64, ['+', ['tc-load', base], 69800]], [buf, ptr, ['i64->ptr', buf_i]], [i, i64, 0]],
                                    [
                                        while,
                                        ['<', i, npfx],
                                        [storex, val, buf, i, 8, 0, [loadx, val, ['i64->ptr', prefix], i, 8, 0]],
                                        ['set!', i, ['+', i, 1]]
                                    ],
                                    ['set!', cur, tail],
                                    [
                                        while,
                                        ['<', i, cnt],
                                        [storex, val, buf, i, 8, 0, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                                        ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]],
                                        ['set!', i, ['+', i, 1]]
                                    ],
                                    [tailcall, "rt_call_clo", clo, cnt, buf_i]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        ['$x2', totb, ['+', 16, ['*', cnt, 8]], p, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]],
                        [vec, val, ['i64->val', ['or', p, 5]]],
                        ['$x2', ns, ['tc-load', 'nursery-start'], ne, ['tc-load', 'nursery-end'], i, 0]
                    ],
                    ['$x3', pp, 0, ['or', [shl, totb, 8], 104], 8, cnt],
                    [
                        'if',
                        ['and', ['==', ['tc-load', 'arena-depth'], 0], ['u<', ['-', p, ns], ['-', ne, ns]]],
                        [
                            'let',
                            [[dst, ptr, ['i64->ptr', ['+', p, 16]]], [c, i64, ['val->i64', tail]]],
                            [
                                while,
                                ['<', i, npfx],
                                [storex, val, dst, i, 8, 0, [loadx, val, ['i64->ptr', prefix], i, 8, 0]],
                                ['set!', i, ['+', i, 1]]
                            ],
                            [
                                while,
                                ['<', i, cnt],
                                [storex, i64, dst, i, 8, 0, ['$x6', c, 7]],
                                ['set!', c, [load, i64, ['i64->ptr', c], 15]],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [
                            progn,
                            [
                                while,
                                ['<', i, npfx],
                                [
                                    'call-void',
                                    "rt_rem_slot",
                                    ['+', ['+', p, 16], ['*', i, 8]],
                                    ['val->i64', [loadx, val, ['i64->ptr', prefix], i, 8, 0]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ],
                            ['set!', cur, tail],
                            [
                                while,
                                ['<', i, cnt],
                                [
                                    'call-void',
                                    "rt_rem_slot",
                                    ['+', ['+', p, 16], ['*', i, 8]],
                                    ['val->i64', [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]
                                ],
                                ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ],
                    ['$x16', ['==', kind, 1], "rt_variadic_add", vec, cnt, 0],
                    ['$x16', ['==', kind, 2], "rt_variadic_mul", vec, cnt, 0],
                    ['$x16', ['==', kind, 3], "rt_variadic_list", vec, cnt, 0],
                    ['$x14', ['==', kind, 4], vec],
                    ['$x16', ['==', kind, 5], "rt_variadic_append", vec, cnt, 0],
                    ['$x16', ['==', kind, 6], "rt_variadic_string_append", vec, cnt, 0],
                    [tailcall, "rt_call_clo_vec", clo, vec]
                ]
            ]
        ],
        [routine, "rt_apply_tp", [[argc, i64], [argv, ptr]], val, [tailcall, "rt_b_apply", argc, argv]],
        [
            routine,
            "rt_b_caar",
            [[p, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', p]]],
                ['if', ['==', w, 7], [ret, [nil]]],
                ['$x16', ['!=', ['and', w, 7], 1], "rt_b_car", p],
                [
                    'let*',
                    [[inner, val, [load, val, ['i64->ptr', ['-', w, 1]], 8]], [w2, i64, ['val->i64', inner]]],
                    ['if', ['==', w2, 7], [ret, [nil]]],
                    ['$x16', ['!=', ['and', w2, 7], 1], "rt_b_car", inner],
                    [ret, [load, val, ['i64->ptr', ['-', w2, 1]], 8]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_cadr",
            [[p, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', p]]],
                ['if', ['==', w, 7], [ret, [nil]]],
                ['$x16', ['!=', ['and', w, 7], 1], "rt_b_cdr", p],
                [
                    'let*',
                    [[inner, val, [load, val, ['i64->ptr', ['-', w, 1]], 16]], [w2, i64, ['val->i64', inner]]],
                    ['if', ['==', w2, 7], [ret, [nil]]],
                    ['$x16', ['!=', ['and', w2, 7], 1], "rt_b_car", inner],
                    [ret, [load, val, ['i64->ptr', ['-', w2, 1]], 8]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_cdar",
            [[p, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', p]]],
                ['if', ['==', w, 7], [ret, [nil]]],
                ['$x16', ['!=', ['and', w, 7], 1], "rt_b_car", p],
                [
                    'let*',
                    [[inner, val, [load, val, ['i64->ptr', ['-', w, 1]], 8]], [w2, i64, ['val->i64', inner]]],
                    ['if', ['==', w2, 7], [ret, [nil]]],
                    ['$x16', ['!=', ['and', w2, 7], 1], "rt_b_cdr", inner],
                    [ret, [load, val, ['i64->ptr', ['-', w2, 1]], 16]]
                ]
            ]
        ]
    ].

%% Part 3 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 7 routines.
% local
xa_air_rt_w1s_hof_routines_part_03() ->
    [
        [
            routine,
            "rt_b_cddr",
            [[p, val]],
            val,
            [
                'let',
                [[w, i64, ['val->i64', p]]],
                ['if', ['==', w, 7], [ret, [nil]]],
                ['$x16', ['!=', ['and', w, 7], 1], "rt_b_cdr", p],
                [
                    'let*',
                    [[inner, val, [load, val, ['i64->ptr', ['-', w, 1]], 16]], [w2, i64, ['val->i64', inner]]],
                    ['if', ['==', w2, 7], [ret, [nil]]],
                    ['$x16', ['!=', ['and', w2, 7], 1], "rt_b_cdr", inner],
                    [ret, [load, val, ['i64->ptr', ['-', w2, 1]], 16]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_member_slow",
            [[x, val], [lst, val]],
            '->',
            [val],
            [
                'let',
                [[cur, val, lst], [is_sb, b1, ['==', ['tc-load', sandbox], 2]]],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    ['if', is_sb, ['call-void', "rt_w1s_sb_tick"]],
                    [
                        'let',
                        [[hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]],
                        ['$x12', [call, "rt_w1d_key_eq", x, hd], [ret, cur]]
                    ],
                    ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                ],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_b_member",
            [[x, val], [lst, val]],
            val,
            [
                '$x8',
                [xw, ['val->i64', x], tg, ['and', xw, 7]],
                [
                    '$x16',
                    [
                        'or',
                        ['==', ['tc-load', sandbox], 2],
                        ['and', ['!=', tg, 3], ['and', ['!=', tg, 0], ['!=', tg, 7]]]
                    ],
                    "rt_w1s_member_slow",
                    x,
                    lst
                ],
                [
                    'let',
                    [[cur, i64, ['val->i64', lst]]],
                    [
                        while,
                        ['==', ['and', ['-', cur, 1], 7], 0],
                        ['$x14', ['==', ['val->i64', [load, val, ['i64->ptr', cur], 7]], xw], ['i64->val', cur]],
                        ['set!', cur, ['val->i64', [load, val, ['i64->ptr', cur], 15]]]
                    ],
                    [ret, [nil]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_assoc_slow",
            [[key, val], [alist, val]],
            '->',
            [val],
            [
                'let',
                [[cur, val, alist], [is_sb, b1, ['==', ['tc-load', sandbox], 2]]],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    ['if', is_sb, ['call-void', "rt_w1s_sb_tick"]],
                    [
                        'let',
                        [[entry, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]],
                        [
                            'if',
                            ['==', ['and', ['val->i64', entry], 7], 1],
                            [
                                'let',
                                [[ek, val, [load, val, ['i64->ptr', ['-', ['val->i64', entry], 1]], 8]]],
                                ['$x12', [call, "rt_w1d_key_eq", key, ek], [ret, entry]]
                            ]
                        ]
                    ],
                    ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                ],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_b_assoc",
            [[key, val], [alist, val]],
            val,
            [
                '$x8',
                [kw, ['val->i64', key], tg, ['and', kw, 7]],
                [
                    '$x16',
                    [
                        'or',
                        ['==', ['tc-load', sandbox], 2],
                        ['and', ['!=', tg, 3], ['and', ['!=', tg, 0], ['!=', tg, 7]]]
                    ],
                    "rt_w1s_assoc_slow",
                    key,
                    alist
                ],
                [
                    '$x9',
                    [cur, ['val->i64', alist]],
                    [
                        while,
                        ['==', ['and', ['-', cur, 1], 7], 0],
                        [
                            '$x9',
                            [ew, ['val->i64', [load, val, ['i64->ptr', cur], 7]]],
                            [
                                '$x13',
                                ['and', ['-', ew, 1], 7],
                                ['$x14', ['==', ['val->i64', [load, val, ['i64->ptr', ew], 7]], kw], ['i64->val', ew]]
                            ]
                        ],
                        ['set!', cur, ['val->i64', [load, val, ['i64->ptr', cur], 15]]]
                    ],
                    [ret, [nil]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_rev_copy_slow",
            [[lst, val], [acc_in, val]],
            '->',
            [val],
            [
                'let',
                [[cur, val, lst], [acc, val, acc_in], [sb, i64, ['tc-load', sandbox]]],
                [
                    'if',
                    ['==', sb, 2],
                    [
                        progn,
                        ['call-void', "rt_sandbox_tick"],
                        [
                            while,
                            ['==', ['and', ['val->i64', cur], 7], 1],
                            ['call-void', "rt_sandbox_tick"],
                            [
                                'let',
                                [
                                    [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                                    [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                                ],
                                ['$x10', acc, [call, "rt_b_cons", hd, acc], cur, tl]
                            ]
                        ],
                        [ret, acc]
                    ]
                ],
                [
                    'if',
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    [
                        'let',
                        [
                            [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                            [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                        ],
                        ['set!', acc, [call, "rt_b_cons", hd, acc]],
                        [tailcall, "rt_w1s_rev_copy", tl, acc]
                    ]
                ],
                [ret, acc]
            ]
        ],
        [
            routine,
            "rt_w1s_rev_copy",
            [[lst, val], [acc_in, val]],
            val,
            ['$x16', ['==', ['tc-load', sandbox], 2], "rt_w1s_rev_copy_slow", lst, acc_in],
            [
                '$x9',
                [cur, ['val->i64', lst], acc, ['val->i64', acc_in], wp, ['hp-get'], lim, ['hl-get']],
                ['$x16', ['u<', lim, 24], "rt_w1s_rev_copy_slow", lst, acc_in],
                [
                    '$x9',
                    [slim, ['-', lim, 24]],
                    [
                        while,
                        ['==', ['and', cur, 7], 1],
                        [
                            '$x11',
                            ['u>', wp, slim],
                            ['hp-set', wp],
                            [tailcall, "rt_w1s_rev_copy_slow", ['i64->val', cur], ['i64->val', acc]]
                        ],
                        [
                            'let*',
                            [['$x2', hd, ['$x6', cur, 7], tl, [load, i64, ['i64->ptr', cur], 15]], [wpp, ptr, ['i64->ptr', wp]]],
                            ['$x3', wpp, 0, 6152, 8, hd, 16, acc],
                            ['set!', acc, ['or', wp, 1]],
                            ['$x23', wp, 24],
                            ['set!', cur, tl]
                        ]
                    ],
                    ['hp-set', wp],
                    [ret, ['i64->val', acc]]
                ]
            ]
        ]
    ].

%% Part 4 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 3 routines.
% local
xa_air_rt_w1s_hof_routines_part_04() ->
    [
        [
            routine,
            "rt_fbip_reverse",
            [[lst, val]],
            val,
            [
                '$x9',
                [c0, ['val->i64', lst]],
                ['$x12', ['and', ['-', c0, 1], 7], [ret, [nil]]],
                ['$x16', ['==', ['tc-load', sandbox], 2], "rt_b_reverse", lst],
                [
                    '$x9',
                    [c1, ['val->i64', [load, val, ['i64->ptr', c0], 15]]],
                    ['$x14', ['==', c1, 7], lst],
                    [
                        '$x8',
                        [
                            ns,
                            ['tc-load', 'nursery-start'],
                            ne,
                            ['tc-load', 'nursery-end'],
                            ab,
                            ['tc-load', 'arena-base'],
                            lo,
                            [select, ['u<=', ab, ns], ns, ab]
                        ],
                        ['$x16', ['u>=', lo, ne], "rt_w1s_rev_copy", lst, [nil]],
                        [
                            '$x9',
                            [lo1, ['+', lo, 1], span, ['-', ne, lo]],
                            ['$x16', ['u>=', ['-', c0, lo1], span], "rt_w1s_rev_copy", lst, [nil]],
                            [store, ptr, ['i64->ptr', c0], 15, ['i64->ptr', 7]],
                            [
                                '$x9',
                                [d1, ['-', c1, lo1]],
                                ['$x12', ['and', d1, 7], [ret, lst]],
                                ['$x16', ['u>=', d1, span], "rt_w1s_rev_copy", ['i64->val', c1], lst],
                                [
                                    '$x9',
                                    [c2, ['val->i64', [load, val, ['i64->ptr', c1], 15]]],
                                    [store, ptr, ['i64->ptr', c1], 15, ['i64->ptr', c0]],
                                    ['$x14', ['==', c2, 7], ['i64->val', c1]],
                                    [
                                        '$x9',
                                        [d2, ['-', c2, lo1]],
                                        ['$x12', ['and', d2, 7], [ret, ['i64->val', c1]]],
                                        ['$x16', ['u>=', d2, span], "rt_w1s_rev_copy", ['i64->val', c2], ['i64->val', c1]],
                                        [
                                            'let',
                                            [[c3, ptr, [load, ptr, ['i64->ptr', c2], 15]]],
                                            [store, ptr, ['i64->ptr', c2], 15, ['i64->ptr', c1]],
                                            ['$x14', ['==', ['ptr->i64', c3], 7], ['i64->val', c2]],
                                            [
                                                'let',
                                                [[cur, ptr, c3], [acc, ptr, ['i64->ptr', c2]]],
                                                [
                                                    while,
                                                    ['==', 1, 1],
                                                    [
                                                        '$x9',
                                                        [da, ['-', ['ptr->i64', cur], lo1]],
                                                        ['$x12', ['and', da, 7], [ret, ['i64->val', ['ptr->i64', acc]]]],
                                                        [
                                                            '$x16',
                                                            ['u>=', da, span],
                                                            "rt_w1s_rev_copy",
                                                            ['i64->val', ['ptr->i64', cur]],
                                                            ['i64->val', ['ptr->i64', acc]]
                                                        ],
                                                        [
                                                            'let',
                                                            [[ca, ptr, [load, ptr, cur, 15]]],
                                                            [store, ptr, cur, 15, acc],
                                                            [
                                                                '$x9',
                                                                [db, ['-', ['ptr->i64', ca], lo1]],
                                                                ['$x12', ['and', db, 7], [ret, ['i64->val', ['ptr->i64', cur]]]],
                                                                [
                                                                    '$x16',
                                                                    ['u>=', db, span],
                                                                    "rt_w1s_rev_copy",
                                                                    ['i64->val', ['ptr->i64', ca]],
                                                                    ['i64->val', ['ptr->i64', cur]]
                                                                ],
                                                                ['let', [[cb, ptr, [load, ptr, ca, 15]]], [store, ptr, ca, 15, cur], ['$x10', acc, ca, cur, cb]]
                                                            ]
                                                        ]
                                                    ]
                                                ]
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
            routine,
            "rt_fbip_vec_set",
            [[v, val], [idx, val], [val_v, val]],
            val,
            ['$x16', ['==', ['tc-load', sandbox], 2], "rt_b_vec_set", v, idx, val_v],
            [
                '$x9',
                [wv, ['val->i64', v], wi, ['val->i64', idx]],
                ['$x16', ['!=', ['and', wv, 7], 5], "rt_b_vec_set", v, idx, val_v],
                [
                    '$x9',
                    [obj, ['-', wv, 5]],
                    [
                        '$x16',
                        ['!=', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 104],
                        "rt_b_vec_set",
                        v,
                        idx,
                        val_v
                    ],
                    [
                        '$x8',
                        [
                            ns,
                            ['tc-load', 'nursery-start'],
                            ne,
                            ['tc-load', 'nursery-end'],
                            ab,
                            ['tc-load', 'arena-base'],
                            lo,
                            ['if', ['u>', ab, ns], ab, ns]
                        ],
                        [
                            '$x11',
                            ['or', ['u>=', lo, ne], ['u>=', ['-', obj, lo], ['-', ne, lo]]],
                            [
                                '$x16',
                                [
                                    'and',
                                    ['==', ab, 0],
                                    ['==', ['tc-load', 'arena-depth'], 0],
                                    ['or', ['==', ['tc-load', sandbox], 0], ['==', ['tc-load', sandbox], 3]],
                                    ['u>=', obj, ['tc-load', 'old-start']],
                                    ['u<', obj, ['tc-load', 'old-bump']]
                                ],
                                "rt_w1s_fbip_vec_set_old",
                                v,
                                idx,
                                val_v
                            ],
                            [tailcall, "rt_b_vec_set", v, idx, val_v]
                        ],
                        ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                        [
                            '$x8',
                            [n, [load, i64, ['i64->ptr', obj], 8], i, [sar, wi, 3]],
                            ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                            ['if', ['or', ['<', i, 0], ['>=', i, n]], [tailcall, "rt_prim_oob_val"]],
                            [storex, val, ['i64->ptr', obj], i, 8, 16, val_v],
                            [ret, v]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fbip_vec_set_old",
            [[v, val], [idx, val], [val_v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', idx]]],
                ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                [
                    '$x8',
                    [obj, ['-', ['val->i64', v], 5], n, [load, i64, ['i64->ptr', obj], 8], i, [sar, wi, 3]],
                    ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                    ['if', ['or', ['<', i, 0], ['>=', i, n]], [tailcall, "rt_prim_oob_val"]],
                    [
                        'let*',
                        [
                            [slot, i64, ['+', ['+', obj, 16], [shl, i, 3]]],
                            [ow, i64, [load, i64, ['i64->ptr', slot], 0]],
                            [otg, i64, ['and', ow, 7]],
                            [nv, i64, ['val->i64', val_v]]
                        ],
                        ['if', ['u>=', ['-', otg, 1], 6], [progn, ['call-void', "rt_rem_slot", slot, nv], [ret, v]]],
                        [
                            'let',
                            [[ns, i64, ['tc-load', 'nursery-start']]],
                            [
                                'if',
                                ['u<', ['-', ['-', ow, otg], ns], ['-', ['tc-load', 'nursery-end'], ns]],
                                [
                                    progn,
                                    [store, val, ['i64->ptr', slot], 0, val_v],
                                    [
                                        impl,
                                        [static, [progn]],
                                        [windows, [progn]],
                                        [wasm32, [progn]],
                                        [
                                            portable,
                                            [
                                                'if',
                                                ['!=', ow, nv],
                                                [
                                                    'let',
                                                    [[ir, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 73800]], 0]]],
                                                    [
                                                        'if',
                                                        [
                                                            'and',
                                                            ['!=', [shl, ir, 16], 0],
                                                            [
                                                                'or',
                                                                ['>=', ir, 0],
                                                                ['and', ['==', otg, 5], ['!=', ['and', ir, -281474976710656], -9223372036854775808]]
                                                            ]
                                                        ],
                                                        [
                                                            'let',
                                                            [[cvo, i64, ['if', ['==', ['and', nv, 7], 1], ['-', nv, 1], 0]]],
                                                            [
                                                                'if',
                                                                [
                                                                    'not',
                                                                    ['and', ['!=', cvo, 0], ['or', ['==', [load, i64, ['i64->ptr', cvo], 8], ow], ['==', [load, i64, ['i64->ptr', cvo], 16], ow]]]
                                                                ],
                                                                [
                                                                    'let*',
                                                                    [[op, ptr, ['i64->ptr', ['-', ow, otg]]], [psub, i64, ['and', [load, i64, op, 0], 248]]],
                                                                    ['if', ['if', ['>=', ir, 0], ['!=', ['and', [shr, 577282354, [shr, psub, 3]], 1], 0], ['or', ['==', psub, 64], ['and', ['==', psub, 168], ['u>=', [load, i64, op, 8], 2048]], ['and', ['==', psub, 104], ['u>=', [load, i64, op, 8], 8192]]]], ['call-void', "rt_lib_drop_idle_if_ten", ['tc-load', base], ow, nv]]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [ret, v]
                                ]
                            ],
                            ['call-void', "rt_rem_slot", slot, nv],
                            [
                                impl,
                                [static, [progn]],
                                [windows, [progn]],
                                [wasm32, [progn]],
                                [
                                    portable,
                                    [
                                        'if',
                                        [
                                            'and',
                                            ['!=', ow, nv],
                                            ['!=', [shl, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 73800]], 0], 16], 0]
                                        ],
                                        ['call-void', "rt_lib_drop_idle_if_ten", ['tc-load', base], ow, nv]
                                    ]
                                ]
                            ],
                            [ret, v]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Part 5 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: compact `rt_apply_list_plain`.
% local
xa_air_rt_w1s_hof_routines_part_05() ->
    [
        [
            routine,
            "rt_apply_list_plain",
            [[clo, val], [args, val]],
            '->',
            [val],
            [
                'let',
                [[cw, i64, ['val->i64', clo]]],
                ['if', ['!=', ['and', cw, 7], 4], [progn, ['call-void', "rt_err_notfn"], [ret, [nil]]]],
                [
                    'let',
                    [[cnt, i64, 0], [cur, val, args]],
                    [
                        while,
                        ['==', ['and', ['val->i64', cur], 7], 1],
                        ['set!', cnt, ['+', cnt, 1]],
                        [
                            'if',
                            ['==', cnt, 1031],
                            [
                                'let*',
                                [
                                    [nm, val, [call, "rt_clo_name", clo]],
                                    [m1, val, [call, "rt_str_append2", [data, "rt_d_w1s_ap_pre"], nm]]
                                ],
                                ['call-void', "rt_fatal_str", [call, "rt_str_append2", m1, [data, "rt_d_w1s_ap_post"]]],
                                [ret, [nil]]
                            ]
                        ],
                        ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                    ],
                    [
                        '$x11',
                        ['!=', ['val->i64', cur], 7],
                        ['call-void', "rt_err_expects", [data, "rt_d_ef_aplist"], ['val->i64', cur]],
                        [ret, [nil]]
                    ],
                    [
                        'if',
                        ['<=', cnt, 16],
                        [
                            '$x9',
                            [arity, ['$x6', ['-', cw, 4], 16]],
                            [
                                'if',
                                ['and', ['>=', arity, 0], ['==', arity, cnt]],
                                [
                                    'let*',
                                    [[buf_i, i64, ['+', ['tc-load', base], 69800]], [buf, ptr, ['i64->ptr', buf_i]], [i, i64, 0]],
                                    ['set!', cur, args],
                                    [
                                        while,
                                        ['<', i, cnt],
                                        [storex, val, buf, i, 8, 0, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                                        ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]],
                                        ['set!', i, ['+', i, 1]]
                                    ],
                                    [tailcall, "rt_call_clo", clo, cnt, buf_i]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            ['$x2', totb, ['+', 16, ['*', cnt, 8]], p, [call, "rt_alloc", totb]],
                            [pp, ptr, ['i64->ptr', p]],
                            [vec, val, ['i64->val', ['or', p, 5]]],
                            ['$x2', ns, ['tc-load', 'nursery-start'], ne, ['tc-load', 'nursery-end'], i, 0]
                        ],
                        ['$x3', pp, 0, ['or', [shl, totb, 8], 104], 8, cnt],
                        [
                            'if',
                            ['and', ['==', ['tc-load', 'arena-depth'], 0], ['u<', ['-', p, ns], ['-', ne, ns]]],
                            [
                                'let',
                                [[dst, ptr, ['i64->ptr', ['+', p, 16]]], [c, i64, ['val->i64', args]]],
                                [
                                    while,
                                    ['<', i, cnt],
                                    [storex, i64, dst, i, 8, 0, ['$x6', c, 7]],
                                    ['set!', c, [load, i64, ['i64->ptr', c], 15]],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ],
                            [
                                progn,
                                ['set!', cur, args],
                                [
                                    while,
                                    ['<', i, cnt],
                                    [
                                        'call-void',
                                        "rt_rem_slot",
                                        ['+', ['+', p, 16], ['*', i, 8]],
                                        ['val->i64', [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]
                                    ],
                                    ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ]
                        ],
                        [tailcall, "rt_call_clo_vec", clo, vec]
                    ]
                ]
            ]
        ]
    ].

%% Assembles the hof-routines Alien-S v2 routine bundle by appending its 5 decomposed parts.
% local
xa_air_rt_w1s_hof_raw() ->
    append(
        xa_air_rt_w1s_hof_routines_part_01(),
        xa_air_rt_w1s_hof_routines_part_02(),
        xa_air_rt_w1s_hof_routines_part_03(),
        xa_air_rt_w1s_hof_routines_part_04(),
        xa_air_rt_w1s_hof_routines_part_05()
    ).

%% Eagerly expanded HOF routines.
xa_air_rt_w1s_hof_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w1s_hof_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Part 1 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 2 routines.
% local
xa_air_rt_w1s_proc_routines_part_01() ->
    [
        [
            routine,
            "rt_w1s_proc_lock",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[lp, ptr, ['i64->ptr', ['sym-addr', "rt_proc_lock"]]]],
                [
                    while,
                    ['==', 1, 1],
                    ['let-mv', [[old, i64], [ok, b1]], [cas, i64, lp, 0, 0, 1], ['if', ok, [break]]],
                    ['spin-hint']
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_proc_unlock",
            nil,
            '->',
            nil,
            [attrs, noguard],
            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_proc_lock"]], 0, 0]
        ]
    ].

%% Part 2 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 1 routines.
% local
xa_air_rt_w1s_proc_routines_part_02() ->
    [[routine, "rt_b_proc_spawn", [[argv, val]], '->', [val], ['call-void', "rt_w1s_chk_cap", 16], [
        'if',
        ['!=', ['and', ['val->i64', argv], 7], 1],
        [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]
    ], [
        '$x8',
        [av_stk, ['ptr->i64', [alloca, 2064]], av_buf, [call, "rt_w1s_argv_build", argv, av_stk]],
        [
            '$x9',
            [slot_idx, -1, handle_i, 0, tab, ['sym-addr', "rt_proc_tab"]],
            ['call-void', "rt_w1s_proc_lock"],
            [
                'let',
                [[i, i64, 0]],
                [
                    while,
                    ['<', i, 64],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', ['+', tab, [shl, i, 5]]], 0], 0],
                        [progn, ['set!', slot_idx, i], [break]]
                    ],
                    ['set!', i, ['+', i, 1]]
                ]
            ],
            [
                '$x11',
                ['<', slot_idx, 0],
                ['call-void', "rt_w1s_proc_unlock"],
                ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_full"]],
                [ret, [nil]]
            ],
            [
                'let*',
                [[gp, ptr, ['i64->ptr', ['sym-addr', "rt_proc_generation"]]], [gen, i64, [load, i64, gp, 0]]],
                [
                    '$x11',
                    ['u>=', gen, 281474976710655],
                    ['call-void', "rt_w1s_proc_unlock"],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_full"]],
                    [ret, [nil]]
                ],
                ['set!', gen, ['+', gen, 1]],
                [store, i64, gp, 0, gen],
                ['set!', handle_i, ['or', [shl, gen, 6], slot_idx]],
                [
                    'let',
                    [[sp, ptr, ['i64->ptr', ['+', tab, [shl, slot_idx, 5]]]]],
                    [store, i64, sp, 0, -1],
                    [store, i64, sp, 8, 0],
                    [store, i64, sp, 16, -1],
                    [store, i64, sp, 24, -1]
                ]
            ],
            ['call-void', "rt_w1s_proc_unlock"],
            [
                '$x8',
                [p_in, ['ptr->i64', [alloca, 8]], p_out, ['ptr->i64', [alloca, 8]], r1, [sys, pipe2, p_in, 524288]],
                [
                    '$x11',
                    ['<', r1, 0],
                    ['call-void', "rt_w1s_proc_lock"],
                    [store, i64, ['i64->ptr', ['+', tab, [shl, slot_idx, 5]]], 0, 0],
                    ['call-void', "rt_w1s_proc_unlock"],
                    ['call-void', "rt_w1s_io_err"],
                    [ret, [nil]]
                ],
                [
                    'let',
                    [[r2, i64, [sys, pipe2, p_out, 524288]]],
                    [
                        '$x11',
                        ['<', r2, 0],
                        ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p_in], 0]]],
                        ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p_in], 4]]],
                        ['call-void', "rt_w1s_proc_lock"],
                        [store, i64, ['i64->ptr', ['+', tab, [shl, slot_idx, 5]]], 0, 0],
                        ['call-void', "rt_w1s_proc_unlock"],
                        ['call-void', "rt_w1s_io_err"],
                        [ret, [nil]]
                    ]
                ],
                [
                    '$x8',
                    [
                        in_rd,
                        [sext, i64, [load, i32, ['i64->ptr', p_in], 0]],
                        in_wr,
                        [sext, i64, [load, i32, ['i64->ptr', p_in], 4]],
                        out_rd,
                        [sext, i64, [load, i32, ['i64->ptr', p_out], 0]],
                        out_wr,
                        [sext, i64, [load, i32, ['i64->ptr', p_out], 4]],
                        pid,
                        [sys, clone, 17, 0, 0, 0, 0]
                    ],
                    [
                        impl,
                        [
                            darwin,
                            [
                                'set!',
                                pid,
                                [
                                    call,
                                    "rt_pal_spawn_exec_search",
                                    [load, i64, ['i64->ptr', av_buf], 0],
                                    av_buf,
                                    [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0],
                                    in_rd,
                                    out_wr,
                                    -1
                                ]
                            ]
                        ],
                        [portable]
                    ],
                    [
                        '$x11',
                        ['<', pid, 0],
                        ['sys-void', close, in_rd],
                        ['sys-void', close, in_wr],
                        ['sys-void', close, out_rd],
                        ['sys-void', close, out_wr],
                        ['call-void', "rt_w1s_proc_lock"],
                        [store, i64, ['i64->ptr', ['+', tab, [shl, slot_idx, 5]]], 0, 0],
                        ['call-void', "rt_w1s_proc_unlock"],
                        ['call-void', "rt_w1s_io_err"],
                        [ret, [nil]]
                    ],
                    [
                        'if',
                        ['==', pid, 0],
                        [
                            '$x9',
                            [
                                cmd0,
                                [load, i64, ['i64->ptr', av_buf], 0],
                                envp,
                                [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0],
                                pbuf,
                                ['ptr->i64', [alloca, 512]]
                            ],
                            ['call-void', "rt_w1s_sig_dfl_child"],
                            ['if', ['==', in_rd, 0], ['sys-void', fcntl, 0, 2, 0], ['sys-void', dup3, in_rd, 0, 0]],
                            ['if', ['==', out_wr, 1], ['sys-void', fcntl, 1, 2, 0], ['sys-void', dup3, out_wr, 1, 0]],
                            ['call-void', "rt_w1s_close_gt2", in_rd],
                            ['call-void', "rt_w1s_close_gt2", in_wr],
                            ['call-void', "rt_w1s_close_gt2", out_rd],
                            ['call-void', "rt_w1s_close_gt2", out_wr],
                            [
                                '$x9',
                                [has_slash, 0, clen, 0],
                                [
                                    while,
                                    ['and', ['<', clen, 480], ['!=', [zext, i64, [load, i8, ['i64->ptr', cmd0], clen]], 0]],
                                    ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', cmd0], clen]], 47], ['set!', has_slash, 1]],
                                    ['set!', clen, ['+', clen, 1]]
                                ],
                                [
                                    '$x12',
                                    has_slash,
                                    ['sys-void', execve, cmd0, av_buf, envp],
                                    [
                                        '$x11',
                                        ['>', clen, 0],
                                        ['call-void', "rt_w1s_exec_try_pfx", [data, "rt_d_w1s_usrbin"], cmd0, pbuf, av_buf, envp],
                                        ['call-void', "rt_w1s_exec_try_pfx", [data, "rt_d_w1s_bin"], cmd0, pbuf, av_buf, envp],
                                        ['call-void', "rt_w1s_exec_try_pfx", [data, "rt_d_w1s_usrlocbin"], cmd0, pbuf, av_buf, envp]
                                    ]
                                ],
                                ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_pspawn_pre"]],
                                ['call-void', "rt_write_all", 2, cmd0, clen],
                                [
                                    'if',
                                    ['!=', has_slash, 0],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_sexec_post2"]],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_sexec_post"]]
                                ],
                                ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]],
                                ['sys-void', exit_group, 127]
                            ]
                        ]
                    ],
                    ['sys-void', close, in_rd],
                    ['sys-void', close, out_wr],
                    ['call-void', "rt_w1s_proc_lock"],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', tab, [shl, slot_idx, 5]]]]],
                        ['$x3', sp, 8, pid, 16, in_wr, 24, out_rd, 0, handle_i]
                    ],
                    ['call-void', "rt_w1s_proc_unlock"],
                    [ret, ['fix-word', [shl, handle_i, 3]]]
                ]
            ]
        ]
    ]]].

%% Part 3 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 2 routines.
% local
xa_air_rt_w1s_proc_routines_part_03() ->
    [
        [
            routine,
            "rt_b_proc_write",
            [[h, val], [data, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 16],
            [
                '$x9',
                [hw, ['val->i64', h], dw, ['val->i64', data]],
                [
                    '$x11',
                    ['!=', ['and', hw, 7], 0],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                    [ret, [nil]]
                ],
                [
                    'let',
                    [[hi, i64, [sar, hw, 3]]],
                    ['$x11', ['<', hi, 64], ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]], [ret, [nil]]],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_proc_tab"], [shl, ['and', hi, 63], 5]]]]],
                        [
                            '$x11',
                            ['==', dw, 7],
                            ['call-void', "rt_w1s_proc_lock"],
                            [
                                '$x11',
                                ['!=', [load, i64, sp, 0], hi],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                                [ret, [nil]]
                            ],
                            [
                                '$x9',
                                [old_fd, [load, i64, sp, 16]],
                                [store, i64, sp, 16, -1],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['if', ['>=', old_fd, 0], ['sys-void', close, old_fd]],
                                [ret, ['$alien:sym:true']]
                            ]
                        ],
                        ['if', ['!=', ['and', dw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                        ['call-void', "rt_w1s_proc_lock"],
                        [
                            '$x11',
                            ['!=', [load, i64, sp, 0], hi],
                            ['call-void', "rt_w1s_proc_unlock"],
                            ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                            [ret, [nil]]
                        ],
                        [
                            '$x9',
                            [fd, [load, i64, sp, 16]],
                            [
                                '$x11',
                                ['<', fd, 0],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ],
                            [
                                'let',
                                [[dupfd, i64, [sys, fcntl, fd, 1030, 0]]],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['if', ['<', dupfd, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                                [
                                    '$x8',
                                    [
                                        so,
                                        ['-', dw, 2],
                                        slen,
                                        [load, i64, ['i64->ptr', so], 8],
                                        rc,
                                        [call, "rt_w1s_write_all_chk", dupfd, ['+', so, 16], slen]
                                    ],
                                    ['sys-void', close, dupfd],
                                    ['if', ['<', rc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                                    [ret, ['$alien:sym:true']]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_proc_read_line",
            [[h, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 16],
            [
                'let',
                [[hw, i64, ['val->i64', h]]],
                [
                    '$x11',
                    ['!=', ['and', hw, 7], 0],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                    [ret, [nil]]
                ],
                [
                    'let',
                    [[hi, i64, [sar, hw, 3]]],
                    ['$x11', ['<', hi, 64], ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]], [ret, [nil]]],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_proc_tab"], [shl, ['and', hi, 63], 5]]]]],
                        ['call-void', "rt_w1s_proc_lock"],
                        [
                            '$x11',
                            ['!=', [load, i64, sp, 0], hi],
                            ['call-void', "rt_w1s_proc_unlock"],
                            ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                            [ret, [nil]]
                        ],
                        [
                            '$x9',
                            [fd, [load, i64, sp, 24]],
                            [
                                '$x11',
                                ['<', fd, 0],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ],
                            [
                                '$x11',
                                ['!=', [shr, fd, 32], 0],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w1s_rl_toolarge"]],
                                [ret, [nil]]
                            ],
                            [
                                'let',
                                [[dupfd, i64, [sys, fcntl, fd, 1030, 0]]],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['if', ['<', dupfd, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                                [
                                    'let',
                                    [[tc, i64, ['tc-load', base]]],
                                    [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, ['+', dupfd, 1]],
                                    [
                                        'let',
                                        [[line, val, [call, "rt_w1s_fd_read_line", dupfd, hi]]],
                                        [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                        ['sys-void', close, dupfd],
                                        [ret, line]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Part 4 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 1 routines.
% local
xa_air_rt_w1s_proc_routines_part_04() ->
    [
        [
            routine,
            "rt_b_proc_wait",
            [[h, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 16],
            [
                'let',
                [[hw, i64, ['val->i64', h]]],
                [
                    '$x11',
                    ['!=', ['and', hw, 7], 0],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                    [ret, [nil]]
                ],
                [
                    'let',
                    [[hi, i64, [sar, hw, 3]]],
                    ['$x11', ['<', hi, 64], ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]], [ret, [nil]]],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_proc_tab"], [shl, ['and', hi, 63], 5]]]]],
                        ['call-void', "rt_w1s_proc_lock"],
                        [
                            '$x11',
                            ['!=', [load, i64, sp, 0], hi],
                            ['call-void', "rt_w1s_proc_unlock"],
                            ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                            [ret, [nil]]
                        ],
                        [
                            '$x8',
                            [
                                pid,
                                [load, i64, sp, 8],
                                in_w,
                                [load, i64, sp, 16],
                                out_raw,
                                [load, i64, sp, 24],
                                out_r,
                                ['if', ['<', out_raw, 0], -1, ['and', out_raw, 2147483647]]
                            ],
                            ['$x3', sp, 0, -1, 8, 0, 16, -1, 24, -1],
                            ['call-void', "rt_w1s_proc_unlock"],
                            ['if', ['>=', in_w, 0], ['sys-void', close, in_w]],
                            [
                                '$x9',
                                [wst, ['ptr->i64', [alloca, 8]], wrc, 0, reaped, 0],
                                [store, i64, ['i64->ptr', wst], 0, 0],
                                [
                                    'if',
                                    ['>=', out_r, 0],
                                    [
                                        'let',
                                        [
                                            [dbuf, i64, ['ptr->i64', [alloca, 2048]]],
                                            [pfd, ptr, [alloca, 8]],
                                            [ts, ptr, [alloca, 16]],
                                            [poll_ms, i64, 5]
                                        ],
                                        [
                                            while,
                                            ['==', 1, 1],
                                            ['set!', wrc, [sys, wait4, pid, wst, 1, 0]],
                                            ['if', ['==', wrc, -4], [continue]],
                                            ['$x12', wrc, [progn, ['set!', reaped, 1], [break]]],
                                            [store, i32, pfd, 0, [trunc, i32, out_r]],
                                            [store, i16, pfd, 4, [trunc, i16, 1]],
                                            [store, i16, pfd, 6, [trunc, i16, 0]],
                                            ['$x3', ts, 0, 0, 8, ['*', poll_ms, 1000000]],
                                            [
                                                'let',
                                                [[prc, i64, [sys, ppoll, ['ptr->i64', pfd], 1, ['ptr->i64', ts], 0, 8]]],
                                                ['if', ['==', prc, -4], [continue]],
                                                ['if', ['<', prc, 0], [break]],
                                                [
                                                    '$x13',
                                                    prc,
                                                    [
                                                        progn,
                                                        ['$x11', ['<', poll_ms, 50], ['$x23', poll_ms, poll_ms], ['$x15', ['>', poll_ms, 50], poll_ms, 50]],
                                                        [continue]
                                                    ]
                                                ],
                                                [
                                                    '$x9',
                                                    [rev, ['and', [sext, i64, [load, i16, pfd, 6]], 65535]],
                                                    ['if', ['==', ['and', rev, 1], 0], [break]],
                                                    ['set!', poll_ms, 5],
                                                    [
                                                        'let',
                                                        [[rc, i64, [sys, read, out_r, dbuf, 2048]]],
                                                        ['if', ['==', rc, -4], [continue]],
                                                        ['if', ['<=', rc, 0], [break]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['sys-void', close, out_r]
                                    ]
                                ],
                                [
                                    '$x13',
                                    reaped,
                                    [while, ['==', 1, 1], ['set!', wrc, [sys, wait4, pid, wst, 0, 0]], ['if', ['!=', wrc, -4], [break]]]
                                ],
                                ['call-void', "rt_w1s_proc_lock"],
                                [store, i64, sp, 0, 0],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['if', ['<', wrc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                                [
                                    '$x8',
                                    [
                                        status,
                                        ['and', [sext, i64, [load, i32, ['i64->ptr', wst], 0]], 65535],
                                        sig,
                                        ['and', status, 127],
                                        code,
                                        ['if', ['==', sig, 0], ['and', [shr, status, 8], 255], ['+', 128, sig]]
                                    ],
                                    [ret, ['fix-word', [shl, code, 3]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Raw compacted proc-routines bundle.
% local
xa_air_rt_w1s_proc_raw() ->
    append(
        xa_air_rt_w1s_proc_routines_part_01(),
        xa_air_rt_w1s_proc_routines_part_02(),
        xa_air_rt_w1s_proc_routines_part_03(),
        xa_air_rt_w1s_proc_routines_part_04()
    ).

%% Assembles the proc-routines Alien-S v2 routine bundle (eagerly expanded).
xa_air_rt_w1s_proc_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w1s_proc_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Part 1 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 10 routines.
% local
xa_air_rt_w1s_cli_routines_part_01() ->
    [
        [
            routine,
            "rt_cli_file_arg",
            [[path_cstr, i64]],
            '->',
            [val],
            ['let', [[p, val, [call, "rt_w1s_str_from_cstr", path_cstr]]], [tailcall, "rt_b_read_file", p]]
        ],
        [
            routine,
            "rt_cli_aln_file_arg",
            [[path_cstr, i64]],
            '->',
            [val],
            [
                'let*',
                [[p, val, [call, "rt_w1s_str_from_cstr", path_cstr]], [src, val, [call, "rt_b_read_file", p]]],
                [tailcall, "rt_parse_lisp", src]
            ]
        ],
        [
            routine,
            "rt_cli_aln_manifest_val",
            [[path, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [content, val, [call, "rt_b_read_file", path]],
                    ['$x2', slen, ['$x6', ['-', ['val->i64', content], 2], 8], pos, 0],
                    [acc, val, [nil]]
                ],
                [
                    while,
                    ['<', pos, slen],
                    [
                        'let*',
                        [
                            [base, i64, ['+', ['-', ['val->i64', content], 2], 16]],
                            [bp, ptr, ['i64->ptr', base]],
                            [eol, i64, pos]
                        ],
                        [while, ['and', ['<', eol, slen], ['!=', ['$x5', bp, eol], 10]], ['$x23', eol, 1]],
                        [
                            '$x9',
                            [ls, pos, le, eol],
                            ['set!', pos, ['if', ['<', eol, slen], ['+', eol, 1], eol]],
                            [
                                while,
                                ['<', ls, le],
                                [
                                    '$x9',
                                    [c, ['$x5', bp, ls]],
                                    ['if', ['or', ['==', c, 32], ['==', c, 9], ['==', c, 13]], ['$x23', ls, 1], [break]]
                                ]
                            ],
                            [
                                while,
                                ['>', le, ls],
                                [
                                    '$x9',
                                    [c, ['$x5', bp, ['-', le, 1]]],
                                    ['if', ['or', ['==', c, 32], ['==', c, 9], ['==', c, 13]], ['$x24', le, 1], [break]]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['<', ls, le], ['!=', ['$x5', bp, ls], 35]],
                                [
                                    'let*',
                                    [
                                        [fname, val, [call, "rt_w1s_str_slice_copy", content, ls, le]],
                                        [fsrc, val, [call, "rt_b_read_file", fname]],
                                        [forms, val, [call, "rt_parse_lisp", fsrc]]
                                    ],
                                    [
                                        while,
                                        ['==', ['and', ['val->i64', forms], 7], 1],
                                        [
                                            'let*',
                                            [
                                                [pobj, i64, ['-', ['val->i64', forms], 1]],
                                                [hd, val, [load, val, ['i64->ptr', pobj], 8]],
                                                [tl, val, [load, val, ['i64->ptr', pobj], 16]]
                                            ],
                                            ['$x10', forms, tl, acc, [call, "rt_b_cons", hd, acc]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [tailcall, "rt_b_reverse", acc]
            ]
        ],
        [
            routine,
            "rt_cli_aln_manifest",
            [[path_cstr, i64]],
            '->',
            [val],
            [
                'let',
                [[p, val, [call, "rt_w1s_str_from_cstr", path_cstr]]],
                [tailcall, "rt_cli_aln_manifest_val", p]
            ]
        ],
        [
            routine,
            "rt_cli_cstr_eq_str",
            [[cstr, i64], [s, val]],
            i64,
            ['if', ['==', cstr, 0], [ret, 0]],
            [
                'let*',
                [
                    ['$x2', sobj, ['-', ['val->i64', s], 2], slen, [load, i64, ['i64->ptr', sobj], 8]],
                    [sp, ptr, ['i64->ptr', ['+', sobj, 16]]],
                    [cp, ptr, ['i64->ptr', cstr]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, slen],
                    [
                        '$x9',
                        [cc, ['$x5', cp, i]],
                        ['if', ['!=', cc, [zext, i64, [load, i8, sp, i]]], [ret, 0]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['$x13', ['$x5', cp, slen], [ret, 1], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_cli_validate_u64",
            [['$x7', val_cstr, max_v]],
            i64,
            ['$x13', val_cstr, [ret, 0]],
            [
                'let',
                [[p, ptr, ['i64->ptr', val_cstr]], ['$x2', acc, 0, n, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [c, [zext, i64, [load, i8, p, n]]],
                        ['if', ['==', c, 0], [break]],
                        ['if', ['or', ['<', c, 48], ['>', c, 57]], [ret, 0]],
                        ['set!', n, ['+', n, 1]],
                        ['if', ['>', n, 18], [ret, 0]],
                        ['set!', acc, ['+', ['*', acc, 10], ['-', c, 48]]]
                    ]
                ],
                ['if', ['or', ['==', n, 0], ['u>', acc, max_v]], [ret, 0], [ret, 1]]
            ]
        ],
        [
            routine,
            "rt_cli_validate_int",
            [[val_cstr, i64]],
            i64,
            ['$x13', val_cstr, [ret, 0]],
            [
                'let',
                [[p, ptr, ['i64->ptr', val_cstr]], [i, i64, 0]],
                [
                    '$x9',
                    [c0, [zext, i64, [load, i8, p, 0]]],
                    ['if', ['or', ['==', c0, 45], ['==', c0, 43]], ['set!', i, 1]]
                ],
                [
                    'let',
                    [[start, i64, i]],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            '$x9',
                            [c, [zext, i64, [load, i8, p, i]]],
                            ['if', ['==', c, 0], [break]],
                            ['if', ['or', ['<', c, 48], ['>', c, 57]], [ret, 0]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    ['if', ['>', i, start], [ret, 1], [ret, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_cli_vcf_die_missing",
            [[flag_cstr, i64]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_vcf_err"]],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_vcf_miss"]],
            ['call-void', "rt_prof_write_cstr_raw", 2, flag_cstr],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_vcf_miss2"]],
            ['sys-void', exit_group, 2],
            [ret]
        ],
        [
            routine,
            "rt_cli_vcf_die_invalid",
            [['$x7', flag_cstr, val_cstr], [detail, val]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_vcf_err"]],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_vcf_inv"]],
            ['call-void', "rt_prof_write_cstr_raw", 2, val_cstr],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_vcf_inv2"]],
            ['call-void', "rt_prof_write_cstr_raw", 2, flag_cstr],
            ['call-void', "rt_write_cstr", 2, detail],
            ['sys-void', exit_group, 2],
            [ret]
        ],
        [
            routine,
            "rt_cli_vcf_die_unknown",
            [[flag_cstr, i64]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_vcf_err"]],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_vcf_unk"]],
            ['call-void', "rt_prof_write_cstr_raw", 2, flag_cstr],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_vcf_unk2"]],
            ['sys-void', exit_group, 2],
            [ret]
        ]
    ].

%% Part 2 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 5 routines.
% local
xa_air_rt_w1s_cli_routines_part_02() ->
    [
        [
            routine,
            "rt_cli_cstr_in_words",
            [[cstr, i64], [s, val]],
            i64,
            ['if', ['==', cstr, 0], [ret, 0]],
            [
                'let*',
                [
                    ['$x2', sobj, ['-', ['val->i64', s], 2], slen, [load, i64, ['i64->ptr', sobj], 8]],
                    [sp, ptr, ['i64->ptr', ['+', sobj, 16]]],
                    [cp, ptr, ['i64->ptr', cstr]],
                    [pos, i64, 0]
                ],
                [
                    while,
                    ['<', pos, slen],
                    [
                        '$x9',
                        [start, pos],
                        [
                            while,
                            ['and', ['<', pos, slen], ['!=', [zext, i64, [load, i8, sp, pos]], 32]],
                            ['set!', pos, ['+', pos, 1]]
                        ],
                        [
                            '$x9',
                            [tlen, ['-', pos, start], j, 0, ok, 1],
                            [
                                '$x11',
                                ['>', tlen, 0],
                                [
                                    while,
                                    ['<', j, tlen],
                                    ['$x11', ['!=', ['$x5', cp, j], ['$x5', sp, ['+', start, j]]], ['set!', ok, 0], [break]],
                                    ['set!', j, ['+', j, 1]]
                                ],
                                ['$x14', ['and', ['!=', ok, 0], ['==', ['$x5', cp, tlen], 0]], 1]
                            ]
                        ],
                        ['if', ['<', pos, slen], ['set!', pos, ['+', pos, 1]]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_cli_is_val_flag",
            [[arg, i64]],
            i64,
            [tailcall, "rt_cli_cstr_in_words", arg, [data, "rt_d_w1s_val_flags"]]
        ],
        [
            routine,
            "rt_cli_is_bool_flag",
            [[arg, i64]],
            i64,
            [tailcall, "rt_cli_cstr_in_words", arg, [data, "rt_d_w1s_bool_flags"]]
        ],
        [
            routine,
            "rt_cli_validate_flags",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [
                    argc,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argc"]], 0],
                    argv,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argv"]], 0],
                    i,
                    1
                ],
                ['$x13', argv, [ret]],
                [
                    while,
                    ['<', i, argc],
                    [
                        '$x9',
                        [arg, [loadx, i64, ['i64->ptr', argv], i, 8, 0]],
                        ['$x13', arg, [break]],
                        ['$x12', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_dd"]], [ret]],
                        [
                            '$x11',
                            [
                                'or',
                                ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_gcsz"]], 0],
                                ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_gcth"]], 0]
                            ],
                            ['set!', i, ['+', i, 1]],
                            ['if', ['>=', i, argc], ['call-void', "rt_cli_vcf_die_missing", arg]],
                            [
                                '$x9',
                                [v, [loadx, i64, ['i64->ptr', argv], i, 8, 0]],
                                [
                                    '$x13',
                                    [call, "rt_cli_validate_u64", v, 4294967296],
                                    ['call-void', "rt_cli_vcf_die_invalid", arg, v, [data, "rt_d_w1s_vcf_invgc"]]
                                ]
                            ],
                            ['set!', i, ['+', i, 1]],
                            [continue]
                        ],
                        [
                            '$x12',
                            [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_s"]],
                            [
                                progn,
                                ['set!', i, ['+', i, 1]],
                                ['if', ['>=', i, argc], ['call-void', "rt_cli_vcf_die_missing", arg]],
                                [
                                    '$x9',
                                    [v, [loadx, i64, ['i64->ptr', argv], i, 8, 0]],
                                    [
                                        '$x13',
                                        [call, "rt_cli_validate_u64", v, 1099511627776],
                                        ['call-void', "rt_cli_vcf_die_invalid", arg, v, [data, "rt_d_w1s_vcf_invs"]]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]],
                                [continue]
                            ]
                        ],
                        [
                            '$x12',
                            [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_bench"]],
                            [
                                progn,
                                ['set!', i, ['+', i, 1]],
                                ['if', ['>=', i, argc], ['call-void', "rt_cli_vcf_die_missing", arg]],
                                [
                                    '$x9',
                                    [v, [loadx, i64, ['i64->ptr', argv], i, 8, 0]],
                                    [
                                        '$x13',
                                        [call, "rt_cli_validate_u64", v, 4294967295],
                                        ['call-void', "rt_cli_vcf_die_invalid", arg, v, [data, "rt_d_w1s_vcf_invb"]]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]],
                                [continue]
                            ]
                        ],
                        [
                            '$x12',
                            [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_intarg"]],
                            [
                                progn,
                                ['set!', i, ['+', i, 1]],
                                ['if', ['>=', i, argc], ['call-void', "rt_cli_vcf_die_missing", arg]],
                                [
                                    '$x9',
                                    [v, [loadx, i64, ['i64->ptr', argv], i, 8, 0]],
                                    [
                                        '$x13',
                                        [call, "rt_cli_validate_int", v],
                                        ['call-void', "rt_cli_vcf_die_invalid", arg, v, [data, "rt_d_w1s_vcf_invint"]]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]],
                                [continue]
                            ]
                        ],
                        [
                            '$x12',
                            [call, "rt_cli_is_val_flag", arg],
                            [
                                progn,
                                ['set!', i, ['+', i, 1]],
                                ['if', ['>=', i, argc], ['call-void', "rt_cli_vcf_die_missing", arg]],
                                ['set!', i, ['+', i, 1]],
                                [continue]
                            ]
                        ],
                        ['$x12', [call, "rt_cli_is_bool_flag", arg], [progn, ['set!', i, ['+', i, 1]], [continue]]],
                        ['call-void', "rt_cli_vcf_die_unknown", arg],
                        [break]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_cli_repl_cstr_eq",
            [['$x7', a, b]],
            i64,
            [
                'let',
                [[pa, ptr, ['i64->ptr', a]], [pb, ptr, ['i64->ptr', b]], [i, i64, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [ca, [zext, i64, [load, i8, pa, i]], cb, [zext, i64, [load, i8, pb, i]]],
                        ['if', ['!=', ca, cb], [ret, 0]],
                        ['if', ['==', ca, 0], [ret, 1]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, 0]
            ]
        ]
    ].

%% Part 3 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 1 routines.
% local
xa_air_rt_w1s_cli_routines_part_03() ->
    [
        [
            routine,
            "rt_cli_repl_readline",
            [['$x7', fd, line_buf, in_buf, st_ptr]],
            i64,
            [
                'let',
                [
                    [lp, ptr, ['i64->ptr', line_buf]],
                    [ip, ptr, ['i64->ptr', in_buf]],
                    [sp, ptr, ['i64->ptr', st_ptr]],
                    ['$x2', n, 0, got, 0]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        '$x9',
                        [pos, [load, i64, sp, 0], end_i, [load, i64, sp, 8], ch, -1],
                        [
                            'if',
                            ['<', pos, end_i],
                            [progn, ['set!', ch, ['$x5', ip, pos]], [store, i64, sp, 0, ['+', pos, 1]]],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    '$x9',
                                    [rc, [sys, read, fd, in_buf, 65536]],
                                    ['if', ['==', rc, -4], [continue]],
                                    ['if', ['<=', rc, 0], [break]],
                                    [store, i64, sp, 8, rc],
                                    ['set!', ch, ['$x5', ip, 0]],
                                    [store, i64, sp, 0, 1],
                                    [break]
                                ]
                            ]
                        ],
                        ['if', ['<', ch, 0], ['if', ['==', got, 0], [ret, -1], [break]]],
                        ['set!', got, 1],
                        ['if', ['==', ch, 10], [break]],
                        ['$x11', ['<', n, 65534], ['$x4', lp, n, ch], ['set!', n, ['+', n, 1]]]
                    ]
                ],
                ['$x15', ['and', ['>', n, 0], ['==', ['$x5', lp, ['-', n, 1]], 13]], n, ['-', n, 1]],
                ['$x4', lp, n, 0],
                [ret, n]
            ]
        ]
    ].

%% Part 4 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 1 routines.
% local
xa_air_rt_w1s_cli_routines_part_04() ->
    [[routine, "rt_cli_run_repl", [['$x7', init_cstr, step_cstr, reply_cstr, tsep_cstr, sfile_cstr, raw_flag]], '->', nil, ['$x9', [etab, ['sym-addr', "xa_exports_table"]], [
        '$x11',
        ['or', ['==', init_cstr, 0], ['==', step_cstr, 0]],
        ['call-void', "rt_fatal_str", [data, "rt_d_w1s_bad_call"]],
        [ret]
    ], ['let', [
        [init_clo, val, [call, "rt_find_export", etab, init_cstr]],
        [step_clo, val, [call, "rt_find_export", etab, step_cstr]],
        [reply_clo, val, ['$x12', reply_cstr, [call, "rt_find_export", etab, reply_cstr], [nil]]]
    ], [
        '$x11',
        [
            'or',
            ['==', ['val->i64', init_clo], 0],
            ['==', ['val->i64', step_clo], 0],
            ['and', ['!=', reply_cstr, 0], ['==', ['val->i64', reply_clo], 0]]
        ],
        ['call-void', "rt_fatal_str", [data, "rt_d_w1s_bad_call"]],
        [ret]
    ], [
        'let*',
        [[state, val, [call, "rt_apply_list", init_clo, [nil]]], [fd, i64, 0]],
        [
            '$x12',
            sfile_cstr,
            [
                progn,
                ['set!', fd, [sys, openat, -100, sfile_cstr, 524288, 0]],
                ['if', ['<', fd, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret]]]
            ]
        ],
        [
            '$x8',
            [
                line_buf,
                [call, "rt_w1s_mmap_anon", 65536, 0],
                turn_buf,
                [call, "rt_w1s_mmap_anon", 1048576, 0],
                in_buf,
                [call, "rt_w1s_mmap_anon", 65536, 0],
                rb_st_addr,
                ['ptr->i64', [alloca, 16]],
                turn_num,
                0,
                eof_flag,
                0
            ],
            [
                '$x11',
                ['or', ['<=', line_buf, 0], ['<=', turn_buf, 0], ['<=', in_buf, 0]],
                ['if', ['>', line_buf, 0], ['sys-void', munmap, line_buf, 65536]],
                ['if', ['>', turn_buf, 0], ['sys-void', munmap, turn_buf, 1048576]],
                ['if', ['>', in_buf, 0], ['sys-void', munmap, in_buf, 65536]],
                ['if', ['and', ['!=', sfile_cstr, 0], ['>=', fd, 0]], ['sys-void', close, fd]],
                ['call-void', "rt_w1s_io_err"],
                [ret]
            ],
            ['$x3', ['i64->ptr', rb_st_addr], 0, 0, 8, 0],
            [
                while,
                ['==', eof_flag, 0],
                [
                    '$x9',
                    [tlen, 0],
                    [
                        '$x12',
                        tsep_cstr,
                        [
                            while,
                            ['==', 1, 1],
                            [
                                '$x9',
                                [rlen, [call, "rt_cli_repl_readline", fd, line_buf, in_buf, rb_st_addr]],
                                ['$x11', ['<', rlen, 0], ['set!', eof_flag, 1], [break]],
                                ['$x12', [call, "rt_cli_repl_cstr_eq", line_buf, tsep_cstr], [break]],
                                [
                                    'if',
                                    ['>', tlen, 0],
                                    ['$x11', ['<', tlen, 1048570], ['$x4', ['i64->ptr', turn_buf], tlen, 10], ['$x23', tlen, 1]]
                                ],
                                [
                                    '$x11',
                                    ['and', ['>', rlen, 0], ['<', ['+', tlen, rlen], 1048570]],
                                    [memcpy, ['i64->ptr', ['+', turn_buf, tlen]], ['i64->ptr', line_buf], rlen],
                                    ['$x23', tlen, rlen]
                                ]
                            ]
                        ],
                        [
                            '$x9',
                            [rlen, [call, "rt_cli_repl_readline", fd, line_buf, in_buf, rb_st_addr]],
                            ['if', ['<', rlen, 0], [break]],
                            [
                                '$x11',
                                ['>', rlen, 0],
                                [memcpy, ['i64->ptr', turn_buf], ['i64->ptr', line_buf], rlen],
                                ['set!', tlen, rlen]
                            ]
                        ]
                    ],
                    ['if', ['and', ['!=', eof_flag, 0], ['==', tlen, 0]], [break]],
                    [
                        'let',
                        [[tp, ptr, ['i64->ptr', turn_buf]], ['$x2', s, 0, e, tlen]],
                        [
                            while,
                            ['<', s, e],
                            [
                                '$x9',
                                [c, ['$x5', tp, s]],
                                [
                                    'if',
                                    ['or', ['==', c, 32], ['==', c, 9], ['==', c, 10], ['==', c, 13]],
                                    ['set!', s, ['+', s, 1]],
                                    [break]
                                ]
                            ]
                        ],
                        [
                            while,
                            ['>', e, s],
                            [
                                '$x9',
                                [c, ['$x5', tp, ['-', e, 1]]],
                                ['if', ['or', ['==', c, 32], ['==', c, 9], ['==', c, 10], ['==', c, 13]], ['$x24', e, 1], [break]]
                            ]
                        ],
                        ['if', ['>=', s, e], [continue]],
                        ['if', ['and', ['==', tsep_cstr, 0], ['==', ['$x5', tp, s], 35]], [continue]],
                        [
                            'if',
                            ['==', ['-', e, s], 4],
                            [
                                '$x9',
                                [
                                    c0,
                                    ['or', ['$x5', tp, s], 32],
                                    c1,
                                    ['or', ['$x5', tp, ['+', s, 1]], 32],
                                    c2,
                                    ['or', ['$x5', tp, ['+', s, 2]], 32],
                                    c3,
                                    ['or', ['$x5', tp, ['+', s, 3]], 32]
                                ],
                                [
                                    'if',
                                    [
                                        'and',
                                        ['==', c2, 105],
                                        ['==', c3, 116],
                                        ['or', ['and', ['==', c0, 113], ['==', c1, 117]], ['and', ['==', c0, 101], ['==', c1, 120]]]
                                    ],
                                    [break]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [tstr, val, [call, "rt_w1s_str_from_buf", ['+', turn_buf, s], ['-', e, s]]],
                                [a1, val, [call, "rt_b_cons", state, [nil]]],
                                [a2, val, [call, "rt_b_cons", tstr, a1]]
                            ],
                            ['set!', state, [call, "rt_apply_list", step_clo, a2]],
                            [
                                'let*',
                                [
                                    [
                                        outv,
                                        val,
                                        ['$x12', reply_cstr, [call, "rt_apply_list", reply_clo, [call, "rt_b_cons", state, [nil]]], state]
                                    ],
                                    [
                                        outs,
                                        val,
                                        ['if', ['==', ['and', ['val->i64', outv], 7], 2], outv, [call, "rt_b_format_sexp", outv]]
                                    ]
                                ],
                                ['$x23', turn_num, 1],
                                [
                                    '$x12',
                                    raw_flag,
                                    [
                                        progn,
                                        ['call-void', "rt_write_cstr", 1, outs],
                                        ['call-void', "rt_write_cstr", 1, [data, "rt_d_nl"]]
                                    ],
                                    [
                                        progn,
                                        ['call-void', "rt_write_cstr", 1, [data, "rt_d_w1s_turn_h1"]],
                                        ['call-void', "rt_prof_write_u64", 1, turn_num],
                                        ['call-void', "rt_write_cstr", 1, [data, "rt_d_w1s_turn_h2"]],
                                        ['call-void', "rt_write_cstr", 1, outs],
                                        ['call-void', "rt_write_cstr", 1, [data, "rt_d_w1s_turn_e1"]],
                                        ['call-void', "rt_prof_write_u64", 1, turn_num],
                                        ['call-void', "rt_write_cstr", 1, [data, "rt_d_w1s_turn_h2"]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            ['sys-void', munmap, line_buf, 65536],
            ['sys-void', munmap, turn_buf, 1048576],
            ['sys-void', munmap, in_buf, 65536],
            ['if', ['and', ['!=', sfile_cstr, 0], ['>=', fd, 0]], ['sys-void', close, fd]]
        ]
    ]]]]].

%% Part 5 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 4 routines.
% local
xa_air_rt_w1s_cli_routines_part_05() ->
    [
        [
            routine,
            "rt_cli_no_comp_daemon",
            nil,
            '->',
            nil,
            ['call-void', "rt_fatal_str", [data, "rt_d_w1s_bad_call"]],
            [ret]
        ],
        [
            routine,
            "rt_cli_run_comp_daemon",
            nil,
            '->',
            nil,
            [
                'let*',
                [
                    [etab, i64, ['sym-addr', "xa_exports_table"]],
                    [
                        pfx_clo,
                        val,
                        [call, "rt_find_export", etab, ['+', ['-', ['val->i64', [data, "rt_d_w1s_dmn_pfx"]], 2], 16]]
                    ],
                    [
                        comp_clo,
                        val,
                        [call, "rt_find_export", etab, ['+', ['-', ['val->i64', [data, "rt_d_w1s_dmn_comp"]], 2], 16]]
                    ]
                ],
                [
                    '$x11',
                    ['or', ['==', ['val->i64', pfx_clo], 0], ['==', ['val->i64', comp_clo], 0]],
                    ['call-void', "rt_fatal_str", [data, "rt_d_w1s_bad_call"]],
                    [ret]
                ],
                [
                    'let',
                    [[pfx, val, [call, "rt_apply_list", pfx_clo, [nil]]]],
                    ['call-void', "rt_w1s_helper_reap", 100],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let',
                            [[line, val, [call, "rt_b_read_line"]]],
                            ['call-void', "rt_w1s_helper_reap", 0],
                            ['if', ['==', ['val->i64', line], 7], [break]],
                            [
                                '$x8',
                                [lobj, ['-', ['val->i64', line], 2], slen, [load, i64, ['i64->ptr', lobj], 8]],
                                ['if', ['<=', slen, 0], [continue]],
                                [
                                    'let*',
                                    [[lp, ptr, ['i64->ptr', ['+', lobj, 16]]], [b0, i64, ['$x5', lp, 0]]],
                                    ['if', ['==', b0, 113], [break]],
                                    [
                                        '$x9',
                                        [is_man, ['if', ['==', b0, 109], 1, 0], p1, 0],
                                        [
                                            while,
                                            ['<', p1, slen],
                                            ['$x9', [c, ['$x5', lp, p1]], ['if', ['or', ['==', c, 9], ['==', c, 32]], [break]], ['$x23', p1, 1]]
                                        ],
                                        ['if', ['>=', p1, slen], [continue]],
                                        [
                                            '$x9',
                                            [p2, ['+', p1, 1]],
                                            [
                                                while,
                                                ['<', p2, slen],
                                                ['$x9', [c, ['$x5', lp, p2]], ['if', ['or', ['==', c, 9], ['==', c, 32]], [break]], ['$x23', p2, 1]]
                                            ],
                                            ['if', ['>=', p2, slen], [continue]],
                                            [
                                                'let*',
                                                [
                                                    [
                                                        src_path,
                                                        val,
                                                        [call, "rt_b_substring", line, ['fix-word', [shl, ['+', p1, 1], 3]], ['fix-word', [shl, p2, 3]]]
                                                    ],
                                                    [
                                                        out_path,
                                                        val,
                                                        [call, "rt_b_substring", line, ['fix-word', [shl, ['+', p2, 1], 3]], ['fix-word', [shl, slen, 3]]]
                                                    ],
                                                    [
                                                        forms,
                                                        val,
                                                        [
                                                            '$x12',
                                                            is_man,
                                                            [call, "rt_cli_aln_manifest_val", src_path],
                                                            [call, "rt_parse_lisp", [call, "rt_b_read_file", src_path]]
                                                        ]
                                                    ],
                                                    [a1, val, [call, "rt_b_cons", pfx, [nil]]],
                                                    [a2, val, [call, "rt_b_cons", forms, a1]],
                                                    [packed, val, [call, "rt_apply_list", comp_clo, a2]],
                                                    ['_w', val, [call, "rt_b_write_elf_raw", out_path, packed]]
                                                ],
                                                ['call-void', "rt_write_cstr", 1, [data, "rt_d_w1s_ok_pfx"]],
                                                ['call-void', "rt_write_cstr", 1, out_path],
                                                ['call-void', "rt_write_cstr", 1, [data, "rt_d_nl"]]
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
            routine,
            "rt_w1s_hex_decode_chunk",
            [[hp, ptr], [nbytes, i64], [dp, ptr]],
            i64,
            [
                'let',
                [[i, i64, 0]],
                [
                    while,
                    ['<', i, nbytes],
                    [
                        '$x8',
                        [
                            j,
                            [shl, i, 1],
                            c0,
                            ['$x5', hp, j],
                            c1,
                            ['$x5', hp, ['+', j, 1]],
                            l0,
                            ['or', c0, 32],
                            l1,
                            ['or', c1, 32],
                            h0,
                            [
                                'if',
                                ['and', ['>=', c0, 48], ['<=', c0, 57]],
                                ['-', c0, 48],
                                ['if', ['and', ['>=', l0, 97], ['<=', l0, 102]], ['-', l0, 87], -1]
                            ],
                            h1,
                            [
                                'if',
                                ['and', ['>=', c1, 48], ['<=', c1, 57]],
                                ['-', c1, 48],
                                ['if', ['and', ['>=', l1, 97], ['<=', l1, 102]], ['-', l1, 87], -1]
                            ]
                        ],
                        ['if', ['or', ['<', h0, 0], ['<', h1, 0]], [ret, 0]],
                        ['$x4', dp, i, ['$x28', h0, 4, h1]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_cli_write_elf_hex",
            [[path, val], [hex_str, val]],
            '->',
            nil,
            [
                '$x9',
                [tag, ['and', ['val->i64', hex_str], 7]],
                [
                    'if',
                    ['==', tag, 2],
                    [
                        '$x8',
                        [ho0, ['-', ['val->i64', hex_str], 2], slen, ['$x6', ho0, 8]],
                        ['$x12', ['and', slen, 1], [progn, ['call-void', "rt_err_type"], [ret]]],
                        [
                            'let*',
                            [[nbytes, i64, [shr, slen, 1]], [raw, val, [call, "rt_w1s_str_alloc_large", nbytes, 0]]],
                            [
                                'if',
                                ['>', nbytes, 0],
                                [
                                    '$x9',
                                    [
                                        ok,
                                        [
                                            call,
                                            "rt_w1s_hex_decode_chunk",
                                            ['i64->ptr', ['+', ['-', ['val->i64', hex_str], 2], 16]],
                                            nbytes,
                                            ['i64->ptr', ['+', ['-', ['val->i64', raw], 2], 16]]
                                        ]
                                    ],
                                    ['$x11', ['==', ok, 0], ['call-void', "rt_err_type"], [ret]]
                                ]
                            ],
                            ['call-void', "rt_cli_write_cstr_file", ['+', ['-', ['val->i64', path], 2], 16], raw, 493],
                            [ret]
                        ]
                    ],
                    [
                        'if',
                        ['!=', tag, 1],
                        [progn, ['call-void', "rt_err_not_str"], [ret]],
                        [
                            '$x9',
                            [cur, ['val->i64', hex_str], tot, 0],
                            [
                                while,
                                ['==', ['and', cur, 7], 1],
                                [
                                    '$x9',
                                    [el, ['$x6', cur, 7]],
                                    ['if', ['!=', ['and', el, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret]]],
                                    [
                                        '$x9',
                                        [slen, ['$x6', ['-', el, 2], 8]],
                                        ['$x12', ['and', slen, 1], [progn, ['call-void', "rt_err_type"], [ret]]],
                                        [
                                            '$x9',
                                            [nb, [shr, slen, 1]],
                                            ['$x11', ['u>', nb, ['-', 67108864, tot]], ['call-void', "rt_err_type"], [ret]],
                                            ['$x23', tot, nb]
                                        ]
                                    ],
                                    ['set!', cur, [load, i64, ['i64->ptr', cur], 15]]
                                ]
                            ],
                            ['$x11', ['!=', cur, 7], ['call-void', "rt_err_type"], [ret]],
                            [
                                'let*',
                                [
                                    [raw, val, [call, "rt_w1s_str_alloc_large", tot, 0]],
                                    ['$x2', dp0, ['+', ['-', ['val->i64', raw], 2], 16], off, 0, p, ['val->i64', hex_str]]
                                ],
                                [
                                    while,
                                    ['==', ['and', p, 7], 1],
                                    [
                                        '$x8',
                                        [el, ['$x6', p, 7], sobj, ['-', el, 2], nb, [shr, [load, i64, ['i64->ptr', sobj], 8], 1]],
                                        [
                                            'if',
                                            ['>', nb, 0],
                                            [
                                                '$x9',
                                                [
                                                    ok,
                                                    [call, "rt_w1s_hex_decode_chunk", ['i64->ptr', ['+', sobj, 16]], nb, ['i64->ptr', ['+', dp0, off]]]
                                                ],
                                                ['$x11', ['==', ok, 0], ['call-void', "rt_err_type"], [ret]],
                                                ['$x23', off, nb]
                                            ]
                                        ],
                                        ['set!', p, ['$x6', p, 15]]
                                    ]
                                ],
                                ['call-void', "rt_cli_write_cstr_file", ['+', ['-', ['val->i64', path], 2], 16], raw, 493],
                                [ret]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_env_flag1",
            [[pfx, val], [plen, i64]],
            i64,
            [
                '$x9',
                [envp, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0], idx, 0],
                ['if', ['==', envp, 0], [ret, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[ent, i64, [loadx, i64, ['i64->ptr', envp], idx, 8, 0]]],
                        ['if', ['==', ent, 0], [break]],
                        ['$x12', [call, "rt_cli_env_prefix_eq1", ent, pfx, plen], [ret, 1]],
                        ['set!', idx, ['+', idx, 1]]
                    ]
                ],
                [ret, 0]
            ]
        ]
    ].

%% Part 6 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 5 routines.
% local
xa_air_rt_w1s_cli_routines_part_06() ->
    [
        [
            routine,
            "rt_w1s_helper_spawn",
            [['$x7', kind, start, 'end']],
            i64,
            [
                impl,
                [
                    static,
                    ['if', ['and', ['==', kind, 1], ['u>=', start, 'end']], [ret, -1]],
                    ['call-void', "rt_w1s_helper_reap", 0],
                    [
                        '$x9',
                        [m, [sys, mmap, 0, 131072, 3, 34, -1, 0]],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, -1]],
                        [
                            '$x8',
                            [
                                stk,
                                ['and', ['+', m, 65535], -65536],
                                tail,
                                ['-', ['+', m, 131072], ['+', stk, 65536]],
                                sp,
                                ['+', stk, 65464]
                            ],
                            ['if', ['u>', stk, m], ['sys-void', munmap, m, ['-', stk, m]]],
                            ['if', ['>', tail, 0], ['sys-void', munmap, ['+', stk, 65536], tail]],
                            [impl, [aarch64, ['set!', sp, ['+', stk, 65472]]]],
                            ['$x3', ['i64->ptr', sp], 0, [sys, getpid], 8, kind, 16, start, 24, 'end'],
                            [
                                '$x9',
                                [pid, [call, "rt_w1s_helper_fork", sp]],
                                ['if', ['<', pid, 0], ['sys-void', munmap, stk, 65536]],
                                [ret, pid]
                            ]
                        ]
                    ]
                ],
                [portable, [ret, -1]]
            ]
        ],
        [
            routine,
            "rt_w1s_helper_fork",
            [[sp, i64]],
            i64,
            [
                impl,
                [
                    static,
                    [
                        '$x9',
                        [pid, [sys, clone, 256, sp, 0, 0, 0]],
                        ['$x16', ['==', pid, 0], "rt_w1s_helper_main"],
                        [ret, pid]
                    ]
                ],
                [portable, [ret, -1]]
            ]
        ],
        [
            routine,
            "rt_w1s_helper_reap",
            [[wait_ms, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    static,
                    [
                        'let',
                        [[ts, ptr, [alloca, 16]], ['$x2', n, 0, waited, 0]],
                        ['$x3', ts, 0, 0, 8, 1000000],
                        [
                            while,
                            ['<', n, 64],
                            [
                                '$x9',
                                [rc, [sys, wait4, -1, 0, 2147483649, 0]],
                                [
                                    'if',
                                    ['>', rc, 0],
                                    ['set!', n, ['+', n, 1]],
                                    [
                                        progn,
                                        ['if', ['or', ['!=', rc, 0], ['>=', waited, wait_ms]], [break]],
                                        ['sys-void', nanosleep, ['ptr->i64', ts], 0],
                                        ['set!', waited, ['+', waited, 1]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_w1s_helper_exit",
            [[stk, i64]],
            '->',
            [i64],
            [attrs, noguard, noreturn],
            [
                impl,
                [static, ['sys-void', munmap, stk, 65536], ['sys-void', exit, 0], [ret, 0]],
                [portable, [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_w1s_helper_fault",
            [['$x7', sig, info, uc]],
            '->',
            [i64],
            [attrs, noguard, noreturn],
            [
                impl,
                [
                    static,
                    [
                        'let',
                        [[pad, ptr, [alloca, 16]]],
                        [store, i64, pad, 0, sig],
                        [tailcall, "rt_w1s_helper_exit", ['and', ['fp-get'], -65536]]
                    ]
                ],
                [portable, [ret, 0]]
            ]
        ]
    ].

%% Part 7 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 4 routines.
% local
xa_air_rt_w1s_cli_routines_part_07() ->
    [
        [
            routine,
            "rt_w1s_helper_main",
            nil,
            '->',
            [i64],
            [attrs, noguard, noreturn],
            [
                impl,
                [
                    static,
                    [
                        'let',
                        [[ts, ptr, [alloca, 16]], [sa, ptr, [alloca, 32]], ['$x2', mb, ['+', ['fp-get'], 8], sig, 1]],
                        [impl, [aarch64, ['set!', mb, ['+', ['fp-get'], 16]]]],
                        [
                            'if',
                            ['<', [sys, close_range, 0, 4294967295, 0], 0],
                            ['let', [[fd, i64, 0]], [while, ['<=', fd, 1024], ['sys-void', close, fd], ['$x23', fd, 1]]]
                        ],
                        ['$x3', sa, 0, 1, 8, 0, 16, 0, 24, 0],
                        [
                            while,
                            ['<=', sig, 31],
                            [
                                'if',
                                ['and', ['!=', sig, 7], ['!=', sig, 9], ['!=', sig, 11], ['!=', sig, 19]],
                                ['sys-void', rt_sigaction, sig, ['ptr->i64', sa], 0, 8]
                            ],
                            ['set!', sig, ['+', sig, 1]]
                        ],
                        [
                            '$x3',
                            sa,
                            0,
                            ['sym-addr', "rt_w1s_helper_fault"],
                            8,
                            67108864,
                            16,
                            ['sym-addr', "rt_w1s_helper_fault"]
                        ],
                        ['sys-void', rt_sigaction, 11, ['ptr->i64', sa], 0, 8],
                        ['sys-void', rt_sigaction, 7, ['ptr->i64', sa], 0, 8],
                        [
                            '$x9',
                            [ppid, ['$x6', mb, 0], kind, ['$x6', mb, 8], p, ['$x6', mb, 16], 'end', ['$x6', mb, 24], n, 0],
                            [
                                '$x11',
                                ['==', kind, 1],
                                ['let-mv', [[old0, i64], [ok0, b1]], [cas, i64, ['i64->ptr', p], 0, 0, 0], ['set!', n, ['+', n, 1]]],
                                ['set!', p, ['+', ['and', p, -4096], 4096]],
                                [
                                    while,
                                    ['u<', p, 'end'],
                                    ['$x13', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]], 0], [break]],
                                    ['if', ['and', ['==', ['and', p, 1048575], 0], ['!=', [sys, getppid], ppid]], [break]],
                                    ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ['i64->ptr', p], 0, 0, 0], ['set!', n, ['+', n, 1]]],
                                    ['set!', p, ['+', p, 4096]]
                                ]
                            ],
                            [
                                '$x11',
                                ['==', kind, 2],
                                ['$x3', ts, 0, 0, 8, 100000],
                                [
                                    while,
                                    ['and', ['<', n, 20000], ['==', [sys, getppid], ppid]],
                                    ['sys-void', nanosleep, ['ptr->i64', ts], 0],
                                    ['set!', n, ['+', n, 1]]
                                ],
                                [store, i64, ts, 8, 2000000],
                                ['sys-void', nanosleep, ['ptr->i64', ts], 0]
                            ],
                            [tailcall, "rt_w1s_helper_exit", ['and', mb, -65536]]
                        ]
                    ]
                ],
                [portable, [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_w1s_init_code_span",
            nil,
            i64,
            [
                '$x9',
                [span, ['-', ['sym-addr', "rt_static_roots_start"], ['sym-addr', "xa_init_program"]]],
                [ret, ['if', ['and', ['u>=', span, 2097152], ['u<', span, 268435456]], span, 0]]
            ]
        ],
        [
            routine,
            "rt_w1s_prefault_init",
            [['$x7', base, sz]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [
                    span,
                    [call, "rt_w1s_init_code_span"],
                    re,
                    ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_end"]], 0]
                ],
                [
                    'if',
                    [
                        'or',
                        ['==', span, 0],
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]], 0], base],
                        ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_opt_sbworker"]], 0], 0]
                    ],
                    [ret]
                ],
                ['if', ['!=', [call, "rt_w1s_env_flag1", [data, "rt_d_w1s_env_noprefault"], 18], 0], [ret]],
                [store, i64, ['i64->ptr', ['+', ['tc-load', base], 176]], 0, 1],
                [
                    '$x8',
                    [
                        start,
                        ['+', base, 524288],
                        end0,
                        ['+', base, ['$x40', span, [shr, span, 1], [call, "rt_w1s_nursery_soft0", sz]]],
                        end1,
                        ['if', ['u<', end0, re], end0, re],
                        'end',
                        ['if', ['u<', ['+', start, 67108864], end1], ['+', start, 67108864], end1]
                    ],
                    ['if', ['u>=', start, 'end'], [ret]],
                    ['$x9', ['_pid', [call, "rt_w1s_helper_spawn", 1, start, 'end']], [ret]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_prefault_nursery",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                [
                    'or',
                    ['u<', ['tc-load', 'gc-bytes-alloc'], 4194304],
                    ['!=', [call, "rt_w1s_init_code_span"], 0],
                    ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_opt_sbworker"]], 0], 0],
                    ['==', ['tc-load', sandbox], 2],
                    ['!=', ['tc-load', 'non-main'], 0]
                ],
                [ret]
            ],
            ['if', ['!=', [call, "rt_w1s_env_flag1", [data, "rt_d_w1s_env_noprefault"], 18], 0], [ret]],
            [store, i64, ['i64->ptr', ['+', ['tc-load', base], 176]], 0, 1],
            [
                '$x8',
                [
                    start,
                    ['+', ['tc-load', 'nursery-start'], 262144],
                    ne,
                    ['tc-load', 'nursery-end'],
                    'end',
                    ['if', ['u<', ['+', start, 67108864], ne], ['+', start, 67108864], ne],
                    '_pid',
                    [call, "rt_w1s_helper_spawn", 1, start, 'end']
                ],
                [ret]
            ]
        ]
    ].

%% Part 8 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 3 routines.
% local
xa_air_rt_w1s_cli_routines_part_08() ->
    [
        [
            routine,
            "rt_w1s_compile_run_p",
            nil,
            i64,
            [
                '$x8',
                [
                    argc,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argc"]], 0],
                    argv,
                    [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argv"]], 0],
                    i,
                    1
                ],
                ['$x13', argv, [ret, 0]],
                [
                    while,
                    ['<', i, argc],
                    [
                        '$x9',
                        [a, ['$x6', ['+', argv, [shl, i, 3]], 0]],
                        [
                            'if',
                            [
                                'or',
                                ['!=', [call, "rt_cli_cstr_eq_str", a, [data, "rt_d_w1s_fl_outelf"]], 0],
                                ['!=', [call, "rt_cli_cstr_eq_str", a, [data, "rt_d_w1s_fl_outhex"]], 0]
                            ],
                            [ret, 1]
                        ]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w1s_exit_detach",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                [
                    'or',
                    ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_opt_sbworker"]], 0], 0],
                    ['==', ['tc-load', sandbox], 2],
                    ['!=', ['tc-load', 'non-main'], 0]
                ],
                [ret]
            ],
            [
                '$x8',
                [
                    ns,
                    ['tc-load', 'nursery-start'],
                    cur,
                    ['hp-get'],
                    used,
                    [
                        '+',
                        ['tc-load', 'gc-bytes-alloc'],
                        ['if', ['and', ['!=', ns, 0], ['u>', cur, ns]], ['-', cur, ns], 0]
                    ]
                ],
                [
                    'if',
                    [
                        'and',
                        ['u<', used, 4194304],
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0]
                    ],
                    [ret]
                ]
            ],
            ['$x12', [call, "rt_w1s_env_flag1", [data, "rt_d_w1s_env_syncexit"], 16], [ret]],
            ['$x9', ['_pid', [call, "rt_w1s_helper_spawn", 2, 0, 0]], [ret]]
        ],
        [
            routine,
            "rt_cli_write_all_chk",
            [['$x7', fd, buf, n, chk]],
            '->',
            nil,
            [attrs, noguard],
            ['$x13', chk, [tailcall, "rt_write_all", fd, buf, n]],
            [
                'let',
                [[off, i64, 0]],
                [
                    while,
                    ['<', off, n],
                    [
                        'let',
                        [[rc, i64, [sys, write, fd, ['+', buf, off], ['-', n, off]]]],
                        [
                            'if',
                            ['==', rc, -4],
                            [continue],
                            [
                                'if',
                                ['<=', rc, 0],
                                [progn, ['sys-void', close, fd], ['call-void', "rt_fatal_str", [data, "rt_d_w1s_io"]]],
                                ['set!', off, ['+', off, rc]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_cli_write_cstr_chk",
            [[fd, i64], [s, val], [chk, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [obj, ['-', ['val->i64', s], 2], slen, [load, i64, ['i64->ptr', obj], 8]],
                [tailcall, "rt_cli_write_all_chk", fd, ['+', obj, 16], slen, chk]
            ]
        ],
        [
            routine,
            "rt_cli_write_cstr_file",
            [[path_cstr, i64], [s, val], [mode, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x9',
                [fd, [sys, openat, -100, path_cstr, 524865, mode]],
                ['if', ['<', fd, 0], ['call-void', "rt_fatal_str", [data, "rt_d_w1s_io"]]],
                ['call-void', "rt_cli_write_cstr_chk", fd, s, 1],
                ['sys-void', fchmod, fd, mode],
                ['sys-void', close, fd]
            ]
        ],
        [
            routine,
            "rt_cli_emit_result",
            [[res, val], ['$x7', raw_flag, out_cstr, outelf_cstr, outelfhex_cstr]],
            '->',
            nil,
            [
                '$x12',
                outelf_cstr,
                [
                    '$x9',
                    [tg, ['and', ['val->i64', res], 7]],
                    [
                        'if',
                        ['==', tg, 1],
                        [
                            'let*',
                            [
                                [path, val, [call, "rt_w1s_str_from_cstr", outelf_cstr]],
                                ['_w', val, [call, "rt_b_write_elf_raw", path, res]]
                            ],
                            ['call-void', "rt_w1s_exit_detach"],
                            [ret]
                        ],
                        [
                            'if',
                            ['==', tg, 2],
                            [
                                progn,
                                ['call-void', "rt_cli_write_cstr_file", outelf_cstr, res, 493],
                                ['call-void', "rt_w1s_exit_detach"],
                                [ret]
                            ],
                            [progn, ['call-void', "rt_err_type"], [ret]]
                        ]
                    ]
                ]
            ],
            [
                '$x12',
                outelfhex_cstr,
                [
                    'let',
                    [[path, val, [call, "rt_w1s_str_from_cstr", outelfhex_cstr]]],
                    ['call-void', "rt_cli_write_elf_hex", path, res],
                    ['call-void', "rt_w1s_exit_detach"],
                    [ret]
                ]
            ],
            [
                '$x12',
                out_cstr,
                [
                    'let',
                    [
                        [
                            s,
                            val,
                            [
                                'if',
                                ['==', raw_flag, 2],
                                [call, "rt_b_format_program", res],
                                [
                                    'if',
                                    ['and', ['!=', raw_flag, 0], ['==', ['and', ['val->i64', res], 7], 2]],
                                    res,
                                    [call, "rt_b_format_sexp", res]
                                ]
                            ]
                        ]
                    ],
                    ['call-void', "rt_cli_write_cstr_file", out_cstr, s, 420],
                    [ret]
                ]
            ],
            [
                'if',
                ['==', raw_flag, 2],
                ['let', [[s, val, [call, "rt_b_format_program", res]]], ['call-void', "rt_write_cstr", 1, s]],
                [
                    'if',
                    ['and', ['!=', raw_flag, 0], ['==', ['and', ['val->i64', res], 7], 2]],
                    ['call-void', "rt_write_cstr", 1, res],
                    [
                        'let',
                        [[s, val, [call, "rt_b_format_sexp", res]]],
                        ['call-void', "rt_write_cstr", 1, s],
                        ['call-void', "rt_write_cstr", 1, [data, "rt_d_nl"]]
                    ]
                ]
            ]
        ]
    ].

%% Part 11 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: compact no-pair CLI result emitter.
% local
xa_air_rt_w1s_cli_routines_part_11() ->
    [
        [
            routine,
            "rt_cli_emit_result_nopair",
            [[res, val], ['$x7', raw_flag, out_cstr, outelf_cstr, outelfhex_cstr]],
            '->',
            nil,
            [
                '$x8',
                [w, ['val->i64', res], tg, ['and', w, 7]],
                [
                    '$x12',
                    outelf_cstr,
                    [
                        progn,
                        ['if', ['!=', tg, 2], [progn, ['call-void', "rt_err_type"], [ret]]],
                        ['call-void', "rt_cli_write_cstr_file", outelf_cstr, res, 493],
                        [ret]
                    ]
                ],
                [
                    '$x12',
                    outelfhex_cstr,
                    [
                        progn,
                        ['if', ['!=', tg, 2], [progn, ['call-void', "rt_err_not_str"], [ret]]],
                        [
                            '$x8',
                            [p, ['+', ['-', w, 2], 16], n, [load, i64, ['i64->ptr', ['-', w, 2]], 8], vi, 0, bad, ['and', n, 1]],
                            [
                                while,
                                ['and', ['==', bad, 0], ['<', vi, n]],
                                [
                                    '$x8',
                                    [c, ['$x5', ['i64->ptr', p], vi], lc, ['or', c, 32]],
                                    ['if', ['and', ['u>', ['-', c, 48], 9], ['u>', ['-', lc, 97], 5]], ['set!', bad, 1]]
                                ],
                                ['set!', vi, ['+', vi, 1]]
                            ],
                            ['if', ['!=', bad, 0], [progn, ['call-void', "rt_err_type"], [ret]]],
                            [
                                '$x9',
                                [fd, [sys, openat, -100, outelfhex_cstr, 524865, 493]],
                                ['if', ['<', fd, 0], ['call-void', "rt_fatal_str", [data, "rt_d_w1s_io"]]],
                                [
                                    '$x9',
                                    [b_i, ['ptr->i64', [alloca, 4096]], i, 0, hi, 0, blen, 0],
                                    [
                                        while,
                                        ['<', i, n],
                                        [
                                            '$x8',
                                            [c, ['$x5', ['i64->ptr', p], i], v, ['if', ['<=', c, 57], ['-', c, 48], ['-', ['or', c, 32], 87]]],
                                            [
                                                '$x13',
                                                ['and', i, 1],
                                                ['set!', hi, [shl, v, 4]],
                                                [
                                                    progn,
                                                    ['$x4', ['i64->ptr', b_i], blen, ['or', hi, v]],
                                                    ['$x23', blen, 1],
                                                    [
                                                        '$x11',
                                                        ['==', blen, 4096],
                                                        ['call-void', "rt_cli_write_all_chk", fd, b_i, 4096, 1],
                                                        ['set!', blen, 0]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        ['set!', i, ['+', i, 1]]
                                    ],
                                    ['if', ['>', blen, 0], ['call-void', "rt_cli_write_all_chk", fd, b_i, blen, 1]]
                                ],
                                ['sys-void', fchmod, fd, 493],
                                ['sys-void', close, fd],
                                [ret]
                            ]
                        ]
                    ]
                ],
                [
                    '$x12',
                    out_cstr,
                    [
                        progn,
                        ['$x11', ['and', ['==', raw_flag, 2], ['!=', w, 7]], ['call-void', "rt_err_pair"], [ret]],
                        [
                            'let',
                            [
                                [
                                    s,
                                    val,
                                    [
                                        'if',
                                        ['==', raw_flag, 2],
                                        [data, "rt_d_empty"],
                                        ['if', ['and', ['!=', raw_flag, 0], ['==', tg, 2]], res, [call, "rt_b_format_sexp", res]]
                                    ]
                                ]
                            ],
                            ['call-void', "rt_cli_write_cstr_file", out_cstr, s, 420],
                            [ret]
                        ]
                    ]
                ],
                [
                    'if',
                    ['==', raw_flag, 2],
                    ['$x11', ['!=', w, 7], ['call-void', "rt_err_pair"], [ret]],
                    [
                        'if',
                        ['and', ['!=', raw_flag, 0], ['==', tg, 2]],
                        ['call-void', "rt_write_cstr", 1, res],
                        [
                            'let',
                            [[s, val, [call, "rt_b_format_sexp", res]]],
                            ['call-void', "rt_write_cstr", 1, s],
                            ['call-void', "rt_write_cstr", 1, [data, "rt_d_nl"]]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Part 9 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: zero-arity CLI `--args` parsers.
% local
xa_air_rt_w1s_cli_routines_part_09() ->
    [
        [
            routine,
            "rt_cli_parse_zero_buf",
            [['$x7', p, n]],
            val,
            [
                '$x9',
                [i, 0, st, 0, depth, 0, ne, 0],
                [
                    while,
                    ['and', ['<', i, n], ['!=', st, 3]],
                    [
                        '$x9',
                        [c, ['$x5', ['i64->ptr', p], i]],
                        [
                            'if',
                            ['==', c, 59],
                            [
                                progn,
                                ['set!', i, ['+', i, 1]],
                                [while, ['and', ['<', i, n], ['!=', ['$x5', ['i64->ptr', p], i], 10]], ['set!', i, ['+', i, 1]]],
                                ['if', ['<', i, n], ['set!', i, ['+', i, 1]]]
                            ],
                            [
                                'if',
                                ['or', ['==', c, 32], ['==', c, 9], ['==', c, 10], ['==', c, 13]],
                                ['set!', i, ['+', i, 1]],
                                [
                                    'if',
                                    ['==', st, 2],
                                    ['set!', st, 3],
                                    [
                                        'if',
                                        ['==', st, 1],
                                        [
                                            progn,
                                            ['set!', i, ['+', i, 1]],
                                            [
                                                'if',
                                                ['==', c, 41],
                                                [progn, ['set!', depth, ['-', depth, 1]], ['$x15', ['==', depth, 0], st, 2]],
                                                [progn, ['set!', ne, 1], ['if', ['==', c, 40], ['set!', depth, ['+', depth, 1]]]]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', c, 40],
                                            [progn, ['$x10', st, 1, depth, 1], ['set!', i, ['+', i, 1]]],
                                            [
                                                'if',
                                                [
                                                    'and',
                                                    ['<=', ['+', i, 3], n],
                                                    ['==', ['or', c, 32], 110],
                                                    ['==', ['or', ['$x5', ['i64->ptr', p], ['+', i, 1]], 32], 105],
                                                    ['==', ['or', ['$x5', ['i64->ptr', p], ['+', i, 2]], 32], 108]
                                                ],
                                                [progn, ['set!', st, 2], ['$x23', i, 3]],
                                                ['set!', st, 3]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['and', ['!=', st, 0], ['!=', st, 2]],
                    ['call-void', "rt_err_arity"],
                    [
                        '$x12',
                        ne,
                        [
                            '$x8',
                            [
                                argc,
                                [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argc"]], 0],
                                argv,
                                [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argv"]], 0],
                                k,
                                1
                            ],
                            [
                                while,
                                ['and', ['!=', argv, 0], ['<', k, argc]],
                                [
                                    '$x12',
                                    [call, "rt_cli_cstr_eq_str", ['$x6', ['+', argv, [shl, k, 3]], 0], [data, "rt_d_w1s_fl_call"]],
                                    ['call-void', "rt_err_arity"]
                                ],
                                ['set!', k, ['+', k, 1]]
                            ]
                        ]
                    ]
                ],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_cli_parse_zero_args",
            [[x, val]],
            val,
            [
                '$x8',
                [w, ['val->i64', x], p, ['+', ['-', w, 2], 16], n, [load, i64, ['i64->ptr', ['-', w, 2]], 8]],
                [tailcall, "rt_cli_parse_zero_buf", p, n]
            ]
        ],
        [
            routine,
            "rt_cli_parse_zero_args_cstr",
            [[x, val]],
            val,
            [
                '$x9',
                [p, ['val->i64', x], n, 0],
                [while, ['!=', [zext, i64, [load, i8, ['i64->ptr', p], n]], 0], ['set!', n, ['+', n, 1]]],
                [tailcall, "rt_cli_parse_zero_buf", p, n]
            ]
        ]
    ].

%% Part 10 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: compact scalar CLI result emitters.
% local
xa_air_rt_w1s_cli_routines_part_10() ->
    [
        [
            routine,
            "rt_cli_emit_qstr",
            [[fd, i64], [s, val], [chk, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                '$x8',
                [
                    w,
                    ['val->i64', s],
                    p,
                    ['+', ['-', w, 2], 16],
                    n,
                    [load, i64, ['i64->ptr', ['-', w, 2]], 8],
                    i,
                    0,
                    b_i,
                    ['ptr->i64', [alloca, 2]]
                ],
                ['call-void', "rt_cli_write_cstr_chk", fd, [data, "rt_d_quote"], chk],
                [
                    while,
                    ['<', i, n],
                    [
                        '$x9',
                        [c, ['$x5', ['i64->ptr', p], i], k, 1],
                        [
                            '$x11',
                            ['or', ['==', c, 34], ['==', c, 92], ['==', c, 10], ['==', c, 9], ['==', c, 13]],
                            [store, i8, ['i64->ptr', b_i], 0, [trunc, i8, 92]],
                            [
                                '$x10',
                                c,
                                ['if', ['==', c, 10], 110, ['if', ['==', c, 9], 116, ['if', ['==', c, 13], 114, c]]],
                                k,
                                2
                            ]
                        ],
                        ['$x4', ['i64->ptr', b_i], ['-', k, 1], c],
                        ['call-void', "rt_cli_write_all_chk", fd, b_i, k, chk]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                ['call-void', "rt_cli_write_cstr_chk", fd, [data, "rt_d_quote"], chk]
            ]
        ],
        [
            routine,
            "rt_cli_emit_result_scalar",
            [[res, val], ['$x7', raw_flag, out_cstr, outelf_cstr, outelfhex_cstr]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    ['$x2', w, ['val->i64', res], tg, ['and', w, 7]],
                    [is_elf, b1, ['or', ['!=', outelf_cstr, 0], ['!=', outelfhex_cstr, 0]]],
                    [
                        '$x2',
                        path,
                        ['$x12', outelf_cstr, outelf_cstr, ['$x12', outelfhex_cstr, outelfhex_cstr, out_cstr]],
                        chk,
                        ['$x12', path, 1, 0]
                    ]
                ],
                [
                    'if',
                    is_elf,
                    [
                        progn,
                        [
                            '$x11',
                            ['!=', tg, 2],
                            ['$x12', outelf_cstr, ['call-void', "rt_err_type"], ['call-void', "rt_err_not_str"]],
                            [ret]
                        ],
                        [
                            'if',
                            ['and', ['==', outelf_cstr, 0], ['!=', outelfhex_cstr, 0]],
                            [
                                '$x8',
                                [p, ['+', ['-', w, 2], 16], n, [load, i64, ['i64->ptr', ['-', w, 2]], 8], vi, 0, bad, ['and', n, 1]],
                                [
                                    while,
                                    ['and', ['==', bad, 0], ['<', vi, n]],
                                    [
                                        '$x8',
                                        [c, ['$x5', ['i64->ptr', p], vi], lc, ['or', c, 32]],
                                        ['if', ['and', ['u>', ['-', c, 48], 9], ['u>', ['-', lc, 97], 5]], ['set!', bad, 1]]
                                    ],
                                    ['set!', vi, ['+', vi, 1]]
                                ],
                                ['if', ['!=', bad, 0], [progn, ['call-void', "rt_err_type"], [ret]]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', raw_flag, 2],
                        ['$x11', ['!=', w, 7], ['call-void', "rt_err_pair"], [ret]],
                        [
                            'if',
                            ['and', ['!=', tg, 0], ['!=', w, 7], ['!=', tg, 3], ['!=', tg, 2]],
                            [progn, ['call-void', "rt_err_type"], [ret]]
                        ]
                    ]
                ],
                [
                    '$x9',
                    [fd, ['$x12', path, [sys, openat, -100, path, 524865, ['if', is_elf, 493, 420]], 1]],
                    ['if', ['<', fd, 0], ['call-void', "rt_fatal_str", [data, "rt_d_w1s_io"]]],
                    [
                        '$x12',
                        outelf_cstr,
                        ['call-void', "rt_cli_write_cstr_chk", fd, res, chk],
                        [
                            '$x12',
                            outelfhex_cstr,
                            [
                                '$x8',
                                [
                                    p,
                                    ['+', ['-', w, 2], 16],
                                    n,
                                    [load, i64, ['i64->ptr', ['-', w, 2]], 8],
                                    b_i,
                                    ['ptr->i64', [alloca, 4096]],
                                    i,
                                    0,
                                    hi,
                                    0,
                                    blen,
                                    0
                                ],
                                [
                                    while,
                                    ['<', i, n],
                                    [
                                        '$x8',
                                        [c, ['$x5', ['i64->ptr', p], i], v, ['if', ['<=', c, 57], ['-', c, 48], ['-', ['or', c, 32], 87]]],
                                        [
                                            '$x13',
                                            ['and', i, 1],
                                            ['set!', hi, [shl, v, 4]],
                                            [
                                                progn,
                                                ['$x4', ['i64->ptr', b_i], blen, ['or', hi, v]],
                                                ['$x23', blen, 1],
                                                [
                                                    '$x11',
                                                    ['==', blen, 4096],
                                                    ['call-void', "rt_cli_write_all_chk", fd, b_i, 4096, chk],
                                                    ['set!', blen, 0]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                ['if', ['>', blen, 0], ['call-void', "rt_cli_write_all_chk", fd, b_i, blen, chk]]
                            ],
                            [
                                'let',
                                [[nl, b1, ['==', out_cstr, 0]]],
                                [
                                    'if',
                                    ['==', raw_flag, 2],
                                    ['set!', nl, ['==', 0, 1]],
                                    [
                                        '$x13',
                                        tg,
                                        [
                                            'let*',
                                            [
                                                [v0, i64, [sar, w, 3]],
                                                [neg, b1, ['<', v0, 0]],
                                                ['$x2', v, ['if', neg, ['-', 0, v0], v0], db, ['ptr->i64', [alloca, 24]], pos, 24]
                                            ],
                                            [
                                                '$x13',
                                                v,
                                                [progn, ['set!', pos, 23], [store, i8, ['i64->ptr', db], 23, [trunc, i8, 48]]],
                                                [
                                                    while,
                                                    ['!=', v, 0],
                                                    [
                                                        'let',
                                                        [[q, i64, [udiv, v, 10]]],
                                                        ['set!', pos, ['-', pos, 1]],
                                                        ['$x4', ['i64->ptr', db], pos, ['+', ['-', v, ['*', q, 10]], 48]],
                                                        ['set!', v, q]
                                                    ]
                                                ]
                                            ],
                                            ['$x11', neg, ['set!', pos, ['-', pos, 1]], ['$x4', ['i64->ptr', db], pos, 45]],
                                            ['call-void', "rt_cli_write_all_chk", fd, ['+', db, pos], ['-', 24, pos], chk]
                                        ],
                                        [
                                            'if',
                                            ['==', w, 7],
                                            ['call-void', "rt_cli_write_cstr_chk", fd, [data, "rt_d_nil"], chk],
                                            [
                                                'if',
                                                ['==', tg, 3],
                                                ['call-void', "rt_cli_write_cstr_chk", fd, [data, "rt_d_t"], chk],
                                                [
                                                    'if',
                                                    ['!=', raw_flag, 0],
                                                    [progn, ['call-void', "rt_cli_write_cstr_chk", fd, res, chk], ['set!', nl, ['==', 0, 1]]],
                                                    ['call-void', "rt_cli_emit_qstr", fd, res, chk]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['if', nl, ['call-void', "rt_cli_write_cstr_chk", fd, [data, "rt_d_nl"], chk]]
                            ]
                        ]
                    ],
                    ['$x12', path, [progn, ['sys-void', fchmod, fd, ['if', is_elf, 493, 420]], ['sys-void', close, fd]]]
                ]
            ]
        ]
    ].

%% Raw compacted cli-routines bundle.
% local
xa_air_rt_w1s_cli_raw() ->
    append(
        xa_air_rt_w1s_cli_routines_part_01(),
        xa_air_rt_w1s_cli_routines_part_02(),
        xa_air_rt_w1s_cli_routines_part_03(),
        xa_air_rt_w1s_cli_routines_part_04(),
        xa_air_rt_w1s_cli_routines_part_05(),
        xa_air_rt_w1s_cli_routines_part_06(),
        xa_air_rt_w1s_cli_routines_part_07(),
        xa_air_rt_w1s_cli_routines_part_08(),
        xa_air_rt_w1s_cli_routines_part_09(),
        xa_air_rt_w1s_cli_routines_part_10(),
        xa_air_rt_w1s_cli_routines_part_11()
    ).

%% Assembles the cli-routines Alien-S v2 routine bundle (eagerly expanded).
xa_air_rt_w1s_cli_routines() ->
    xa_air_rt_w1n_expand_list(xa_air_rt_w1s_cli_raw(), nil, xa_air_rt_w1n_stmpl(), nil).

%% Expose the OS CSPRNG to scripts without relying on a device path or a subprocess.
xa_air_rt_w1s_entropy_routines() ->
    [
        [
            routine,
            "rt_b_sys_random_bytes",
            [[nv, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            [
                'let',
                [[n, i64, [call, "rt_val_to_raw_i64", nv]]],
                ['if', ['u>', n, 256], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['==', n, 0], [ret, [data, "rt_d_empty"]]],
                [
                    'let',
                    [[buf, i64, ['ptr->i64', [alloca, 256]]], [off, i64, 0]],
                    [
                        while,
                        ['<', off, n],
                        [
                            'let',
                            [[got, i64, [sys, getrandom, ['+', buf, off], ['-', n, off], 0]]],
                            ['if', ['==', got, -4], [continue]],
                            ['if', ['<=', got, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                            ['set!', off, ['+', off, got]]
                        ]
                    ],
                    [ret, [call, "rt_w1s_str_from_buf", buf, n]]
                ]
            ]
        ]
    ].

%% Public export concatenating all Wave 1 System Alien-S v2 routine groups for AIR runtime assembly.
xa_air_rt_w1s_routines() ->
    append(
        xa_air_rt_w1s_hof_routines(),
        xa_air_rt_w1s_gc_arena_routines(),
        xa_air_rt_w1s_os_io_routines(),
        xa_air_rt_w1s_entropy_routines(),
        xa_air_rt_w1s_unix_routines(),
        xa_air_rt_w1s_proc_routines(),
        xa_air_rt_w1s_lisp_io_routines(),
        xa_air_rt_w1s_cli_routines(),
        xa_air_rt_w1s_nursery_routines()
    ).

%% Lazy Wave 1 System routines keeping compacted HOF, GC arena, OS I/O, Unix, proc, and CLI bodies unexpanded until reachable.
xa_air_rt_w1s_routines_lazy() ->
    append(
        xa_air_rt_w1n_lazy_list(xa_air_rt_w1s_hof_raw(), w2p, nil, nil),
        xa_air_rt_w1s_gc_arena_routines_lazy(),
        xa_air_rt_w1s_os_io_routines_lazy(),
        xa_air_rt_w1s_entropy_routines(),
        xa_air_rt_w1s_unix_routines_lazy(),
        xa_air_rt_w1n_lazy_list(xa_air_rt_w1s_proc_raw(), w2p, nil, nil),
        xa_air_rt_w1s_lisp_io_routines(),
        xa_air_rt_w1n_lazy_list(xa_air_rt_w1s_cli_raw(), w2p, nil, nil),
        xa_air_rt_w1s_nursery_routines()
    ).

%% Alien semantics helpers

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

